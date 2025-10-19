//
//  Exportimport.swift
//  NotesJSON
import Foundation
import CoreData

//Mark: DTO for portable JSON

public struct NoteDTO: Codable, Hashable {
    public let title: String
    public let content: String
    public let timestamp: Date
}
    
struct Notekey: Hashable {
    let title: String
    let timestamp: Date
}
    // MAP Core Data DTO (data transfer )
public func makeDTO(from notes: [Note]) -> [NoteDTO] {
    notes.compactMap { n in
        guard let title = n.title,
              let content = n.content,
              let ts = n.timestamp else {
            return nil
        }
        return NoteDTO(title: title, content: content, timestamp: ts)
    }
}
// Fetch all notes with a consistent sort
public func fetchAllNotes(_ ctx: NSManagedObjectContext) throws -> [Note] {
    let req: NSFetchRequest<Note> = Note.fetchRequest()
    req.sortDescriptors = [NSSortDescriptor(keyPath: \Note.timestamp, ascending: false)]
    return try ctx.fetch(req)
}

//Mark FileManager helper

public func documentURL() -> URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
}
public func printDocumentsURL() {
    let u = documentURL()
    print(" Documents url:", u.path)
}
// Programmtic export to Document with timestamp filename
@discardableResult
public func exportNotesToDocuments(_ notes: [Note]) throws -> URL {
    let dtos = makeDTO(from: notes)
    let data = try JSONEncoder().encode(dtos)
    let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
    let url = documentURL().appendingPathComponent("notes-\(stamp).json")
    try data.write(to: url, options: .atomic)
    print("Export to:", url.path)
    return url
    
}
////Decode from Data -> DTO
///
public func decodeNoteDTO(from data: Data) throws -> [NoteDTO] {
    try JSONDecoder().decode([NoteDTO].self, from: data)
}
// Import from URL -> Core Data
public func importNotes(from url: URL, into ctx: NSManagedObjectContext, replace: Bool)
throws {
    let data = try Data(contentsOf: url)
    let dtos = try decodeNoteDTO(from: data)
    try importNotes(from: dtos, into: ctx, replace: replace)
}
// Import from DTO -> Core Data (replace or mrge)

public func importNotes(from dtos: [NoteDTO], into ctx: NSManagedObjectContext, replace: Bool) throws{
    if replace {
        try deleteAllNotes(in: ctx)
    }
    // Build a set for deduple if merging
    
    var existingKeys = Set<Notekey>()
    
    if !replace {
        let existing = try fetchAllNotes(ctx)
        existingKeys = Set(existing.compactMap { keyFor($0) })
    }
    for dto in dtos {
            let key = Notekey(title: dto.title, timestamp: dto.timestamp)
            if replace || !existingKeys.contains(key) {
                let n = Note(context: ctx)
                n.title = dto.title
                n.content = dto.content
                n.timestamp = dto.timestamp
            }
        }
                           try ctx.save()
                           print("Import complete. replace=\(replace) count=\(dtos.count)")
    }
    
    //Delete al notes batch delete
    
    public func deleteAllNotes(in ctx: NSManagedObjectContext) throws {
        let f: NSFetchRequest<NSFetchRequestResult> = Note.fetchRequest()
        let d = NSBatchDeleteRequest(fetchRequest: f)
        try ctx.execute(d)
        try ctx.save()
        print("all notes deleted")
    }
    //Build a debupe key for a Note
    
    private func keyFor(_ note: Note) -> Notekey? {
        guard let title = note.title, let ts = note.timestamp else {return nil}
        return Notekey(title: title, timestamp: ts)
    }

