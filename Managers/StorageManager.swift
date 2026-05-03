// StorageManager.swift
// ClipboardManager
//
// Singleton wrapper around NSPersistentContainer (local SQLite store).
// CloudKit sync can be layered on later by switching to
// NSPersistentCloudKitContainer once the iCloud capability is configured.
//
// Rules enforced:
//  • `static let shared` — the only way to obtain an instance.
//  • `bgContext` is a `lazy var` — one persistent background context for all writes.
//  • All writes go through `bgContext.perform {}`.
//  • Read operations use `container.viewContext` (main thread).

import Foundation
import CoreData
import Combine

final class StorageManager {

    // MARK: - Singleton
    static let shared = StorageManager()

    // MARK: - CoreData stack
    private let container: NSPersistentContainer

    /// Single persistent background context used for all mutations.
    /// Must be `lazy var` — a computed property would return a new context each call,
    /// breaking the upsert logic.
    lazy var bgContext: NSManagedObjectContext = {
        let ctx = container.newBackgroundContext()
        ctx.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        ctx.automaticallyMergesChangesFromParent = true
        return ctx
    }()

    // MARK: - Init (private)
    private init() {
        container = NSPersistentContainer(name: Constants.CoreData.modelName)

        // Ensure the store is placed in Application Support (persists across launches).
        let storeURL = NSPersistentContainer.defaultDirectoryURL()
            .appendingPathComponent("\(Constants.CoreData.modelName).sqlite")

        let description: NSPersistentStoreDescription
        if let existing = container.persistentStoreDescriptions.first {
            description = existing
            description.url = storeURL
        } else {
            description = NSPersistentStoreDescription(url: storeURL)
            container.persistentStoreDescriptions = [description]
        }

        // Keep history tracking on — useful if CloudKit is added later.
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)

        container.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                print("""
                    StorageManager: failed to load persistent store.
                    URL:    \(storeDescription.url?.absoluteString ?? "n/a")
                    Error:  \(error.localizedDescription)
                    Detail: \(error.userInfo)
                    """)
            } else {
                print("StorageManager: store loaded at \(storeDescription.url?.path ?? "unknown")")
            }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    // MARK: - Fetch all (view context, main thread)
    func fetchAll() -> [ClipItem] {
        let request = ClipItemMO.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(key: "isPinned",  ascending: false),
            NSSortDescriptor(key: "timestamp", ascending: false),
        ]
        do {
            return try container.viewContext.fetch(request).compactMap { $0.toClipItem() }
        } catch {
            print("StorageManager.fetchAll: \(error)")
            return []
        }
    }

    // MARK: - Filtered fetch
    func fetch(matching query: String, type: ClipType? = nil) -> [ClipItem] {
        let request = ClipItemMO.fetchRequest()
        var predicates: [NSPredicate] = []

        if !query.isEmpty {
            predicates.append(
                NSPredicate(format: "content CONTAINS[cd] %@", query)
            )
        }
        if let type = type {
            predicates.append(
                NSPredicate(format: "typeRaw == %@", type.rawValue)
            )
        }
        if !predicates.isEmpty {
            request.predicate = NSCompoundPredicate(
                andPredicateWithSubpredicates: predicates
            )
        }
        request.sortDescriptors = [
            NSSortDescriptor(key: "timestamp", ascending: false),
        ]
        do {
            return try container.viewContext.fetch(request).compactMap { $0.toClipItem() }
        } catch {
            print("StorageManager.fetch: \(error)")
            return []
        }
    }

    // MARK: - Duplicate check (view context, main thread)
    /// Returns `true` when no existing record has the same contentHash.
    func isUnique(_ hash: String) -> Bool {
        let request = ClipItemMO.fetchRequest()
        request.predicate = NSPredicate(format: "contentHash == %@", hash)
        request.fetchLimit = 1
        do {
            return try container.viewContext.count(for: request) == 0
        } catch {
            return true   // on error, assume unique so we don't silently lose items
        }
    }

    // MARK: - Save (background context)
    func save(_ item: ClipItem) {
        bgContext.perform { [weak self] in
            guard let self = self else { return }
            let mo = self.findOrCreate(id: item.id, in: self.bgContext)
            mo.update(from: item)
            self.saveContext(self.bgContext)
        }
    }

    // MARK: - Delete (background context)
    func delete(_ item: ClipItem) {
        bgContext.perform { [weak self] in
            guard let self = self else { return }
            let request = ClipItemMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", item.id as CVarArg)
            do {
                let results = try self.bgContext.fetch(request)
                results.forEach { self.bgContext.delete($0) }
                self.saveContext(self.bgContext)
            } catch {
                print("StorageManager.delete: \(error)")
            }
        }
    }

    // MARK: - Retention policy
    /// Deletes non-pinned items that are older than `days` days OR exceed `maxItems`.
    func applyRetentionPolicy(days: Int, maxItems: Int) {
        bgContext.perform { [weak self] in
            guard let self = self else { return }

            // --- Time-based trim ---
            let cutoff = Calendar.current.date(
                byAdding: .day, value: -days, to: Date()
            ) ?? Date.distantPast

            let timeRequest = ClipItemMO.fetchRequest()
            timeRequest.predicate = NSPredicate(
                format: "timestamp < %@ AND isPinned == NO",
                cutoff as NSDate
            )
            do {
                let old = try self.bgContext.fetch(timeRequest)
                old.forEach { self.bgContext.delete($0) }
            } catch {
                print("StorageManager.applyRetentionPolicy (time): \(error)")
            }

            // --- Count-based trim ---
            let countRequest = ClipItemMO.fetchRequest()
            countRequest.predicate = NSPredicate(format: "isPinned == NO")
            countRequest.sortDescriptors = [
                NSSortDescriptor(key: "timestamp", ascending: false),
            ]
            do {
                let unpinned = try self.bgContext.fetch(countRequest)
                if unpinned.count > maxItems {
                    unpinned.suffix(from: maxItems).forEach { self.bgContext.delete($0) }
                }
            } catch {
                print("StorageManager.applyRetentionPolicy (count): \(error)")
            }

            self.saveContext(self.bgContext)
        }
    }

    // MARK: - Private helpers

    /// Fetches the existing managed object with the given UUID, or inserts a new one.
    private func findOrCreate(id: UUID, in context: NSManagedObjectContext) -> ClipItemMO {
        let request = ClipItemMO.fetchRequest()
        request.predicate  = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1

        if let existing = try? context.fetch(request).first {
            return existing
        }
        // Insert new
        let entity = NSEntityDescription.entity(
            forEntityName: "ClipItemMO", in: context
        )!
        return ClipItemMO(entity: entity, insertInto: context)
    }

    private func saveContext(_ context: NSManagedObjectContext) {
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("StorageManager.saveContext: \(error)")
            context.rollback()
        }
    }
}
