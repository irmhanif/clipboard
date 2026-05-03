// ClipItemMO+CoreDataProperties.swift
// ClipboardManager

import Foundation
import CoreData

extension ClipItemMO {

    @nonobjc public class func fetchRequest() -> NSFetchRequest<ClipItemMO> {
        return NSFetchRequest<ClipItemMO>(entityName: "ClipItemMO")
    }

    // MARK: - @NSManaged properties
    // All optional="YES" for CloudKit compatibility.
    // Scalar Bools (isPinned, isSensitive) use usesScalarValueType="YES" in the model.

    @NSManaged public var id:           UUID?
    @NSManaged public var content:      String?
    @NSManaged public var typeRaw:      String?
    @NSManaged public var timestamp:    Date?
    @NSManaged public var isPinned:     Bool
    @NSManaged public var isSensitive:  Bool      // blurs row; future: route to local-only store
    @NSManaged public var tagsRaw:      String?
    @NSManaged public var contentHash:  String?
    @NSManaged public var imageData:    Data?
}

extension ClipItemMO: Identifiable {}

// MARK: - Conversion helpers
extension ClipItemMO {

    func toClipItem() -> ClipItem? {
        guard
            let id        = id,
            let content   = content,
            let typeRaw   = typeRaw,
            let type      = ClipType(rawValue: typeRaw),
            let timestamp = timestamp
        else { return nil }

        let tags = tagsRaw?
            .split(separator: ",", omittingEmptySubsequences: true)
            .map(String.init) ?? []

        return ClipItem(
            id:          id,
            content:     content,
            type:        type,
            timestamp:   timestamp,
            isPinned:    isPinned,
            isSensitive: isSensitive,
            tags:        tags,
            imageData:   imageData
        )
    }

    func update(from item: ClipItem) {
        id          = item.id
        content     = item.content
        typeRaw     = item.type.rawValue
        timestamp   = item.timestamp
        isPinned    = item.isPinned
        isSensitive = item.isSensitive
        tagsRaw     = item.tags.isEmpty ? nil : item.tags.joined(separator: ",")
        contentHash = item.contentHash
        imageData   = item.imageData
    }
}
