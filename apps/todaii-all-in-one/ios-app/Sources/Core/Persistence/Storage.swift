import CoreData
import Foundation

// Port of Storage / MyDictDB (track-isolated CoreData repository supporting SQLite & inMemory test store)
final class Storage {
    static let shared = Storage(inMemory: false)

    let container: NSPersistentContainer
    private var context: NSManagedObjectContext { container.viewContext }

    init(inMemory: Bool = false) {
        let model = CoreDataSchema.buildModel()
        container = NSPersistentContainer(name: "TodaiiAllInOne", managedObjectModel: model)
        if inMemory {
            let desc = NSPersistentStoreDescription()
            desc.type = NSInMemoryStoreType
            container.persistentStoreDescriptions = [desc]
        }
        container.loadPersistentStores { _, error in
            if let error = error {
                NSLog("CoreData load error: \(error.localizedDescription)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    private func saveContext() {
        context.performAndWait {
            if context.hasChanges {
                do { try context.save() } catch {
                    NSLog("CoreData save error: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - News State (Read / Favorite)
    func markNewsRead(news: News, track: TodaiiTrack) {
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            req.predicate = NSPredicate(format: "id == %@ AND track == %@", news.id, track.rawValue)
            let obj = (try? context.fetch(req).first) ?? NSEntityDescription.insertNewObject(forEntityName: "NewsData", into: context)
            obj.setValue(news.id, forKey: "id")
            obj.setValue(track.rawValue, forKey: "track")
            obj.setValue(true, forKey: "isRead")
            obj.setValue(news.level ?? "", forKey: "level")
            obj.setValue(Date(), forKey: "readAt")
            if let jsonData = try? JSONEncoder().encode(news),
               let jsonStr = String(data: jsonData, encoding: .utf8) {
                obj.setValue(jsonStr, forKey: "valueData")
            }
        }
        recordDailyActivity(track: track, articlesDelta: 1, wordsDelta: 0, examsDelta: 0)
        saveContext()
        NotificationCenter.default.post(name: .todaiiSavedStateDidChange, object: nil)
    }

    func toggleNewsFavorite(news: News, track: TodaiiTrack) -> Bool {
        var newState = false
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            req.predicate = NSPredicate(format: "id == %@ AND track == %@", news.id, track.rawValue)
            let obj = (try? context.fetch(req).first) ?? NSEntityDescription.insertNewObject(forEntityName: "NewsData", into: context)
            let cur = (obj.value(forKey: "isFavorite") as? Bool) ?? false
            newState = !cur
            obj.setValue(news.id, forKey: "id")
            obj.setValue(track.rawValue, forKey: "track")
            obj.setValue(newState, forKey: "isFavorite")
            if let jsonData = try? JSONEncoder().encode(news),
               let jsonStr = String(data: jsonData, encoding: .utf8) {
                obj.setValue(jsonStr, forKey: "valueData")
            }
        }
        saveContext()
        NotificationCenter.default.post(name: .todaiiSavedStateDidChange, object: nil)
        return newState
    }

    func isNewsFavorite(id: String, track: TodaiiTrack) -> Bool {
        var fav = false
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            req.predicate = NSPredicate(format: "id == %@ AND track == %@ AND isFavorite == YES", id, track.rawValue)
            fav = ((try? context.count(for: req)) ?? 0) > 0
        }
        return fav
    }

    func favoriteNews(for track: TodaiiTrack) -> [News] {
        var items: [News] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            req.predicate = NSPredicate(format: "track == %@ AND isFavorite == YES", track.rawValue)
            let rows = (try? context.fetch(req)) ?? []
            for row in rows {
                if let str = row.value(forKey: "valueData") as? String,
                   let data = str.data(using: .utf8),
                   let news = try? JSONDecoder().decode(News.self, from: data) {
                    items.append(news)
                }
            }
        }
        return items
    }

    // MARK: - Saved Words & Notebooks
    func saveWord(_ entry: UnifiedDictEntry, category: String = "General") {
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "DictWordsData")
            req.predicate = NSPredicate(format: "word == %@ AND track == %@ AND category == %@", entry.word, entry.track.rawValue, category)
            let obj = (try? context.fetch(req).first) ?? NSEntityDescription.insertNewObject(forEntityName: "DictWordsData", into: context)
            obj.setValue(entry.track.rawValue, forKey: "track")
            obj.setValue(entry.word, forKey: "word")
            obj.setValue(entry.phonetic, forKey: "phonetic")
            obj.setValue(entry.mean, forKey: "mean")
            obj.setValue(entry.extraNote, forKey: "note")
            obj.setValue(category, forKey: "category")
            obj.setValue(entry.levelBadge ?? "", forKey: "level")
            obj.setValue(true, forKey: "isFavorite")
            obj.setValue(Date(), forKey: "date")
            obj.setValue(Date().timeIntervalSince1970, forKey: "update_timestamp")
        }
        ensureCategory(name: category, track: entry.track)
        recordDailyActivity(track: entry.track, articlesDelta: 0, wordsDelta: 1, examsDelta: 0)
        saveContext()
        NotificationCenter.default.post(name: .todaiiSavedStateDidChange, object: nil)
    }

    func deleteSavedWord(_ word: String, track: TodaiiTrack, category: String) {
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "DictWordsData")
            req.predicate = NSPredicate(format: "word == %@ AND track == %@ AND category == %@", word, track.rawValue, category)
            if let rows = try? context.fetch(req) {
                for r in rows { context.delete(r) }
            }
        }
        saveContext()
        NotificationCenter.default.post(name: .todaiiSavedStateDidChange, object: nil)
    }

    func savedWords(for track: TodaiiTrack?, category: String? = nil) -> [SavedWordRecord] {
        var result: [SavedWordRecord] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "DictWordsData")
            var preds: [NSPredicate] = []
            if let track = track {
                preds.append(NSPredicate(format: "track == %@", track.rawValue))
            }
            if let category = category, !category.isEmpty, category != "All" {
                preds.append(NSPredicate(format: "category == %@", category))
            }
            if !preds.isEmpty {
                req.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: preds)
            }
            req.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
            let rows = (try? context.fetch(req)) ?? []
            for r in rows {
                let rawTrack = (r.value(forKey: "track") as? String) ?? "japanese"
                let tr = TodaiiTrack(rawValue: rawTrack) ?? .japanese
                result.append(SavedWordRecord(
                    word: (r.value(forKey: "word") as? String) ?? "",
                    phonetic: (r.value(forKey: "phonetic") as? String) ?? "",
                    mean: (r.value(forKey: "mean") as? String) ?? "",
                    note: (r.value(forKey: "note") as? String) ?? "",
                    category: (r.value(forKey: "category") as? String) ?? "General",
                    level: (r.value(forKey: "level") as? String) ?? "",
                    track: tr,
                    date: (r.value(forKey: "date") as? Date) ?? Date()
                ))
            }
        }
        return result
    }

    func ensureCategory(name: String, track: TodaiiTrack) {
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CategoryData")
            req.predicate = NSPredicate(format: "name == %@ AND track == %@", name, track.rawValue)
            if ((try? context.count(for: req)) ?? 0) == 0 {
                let obj = NSEntityDescription.insertNewObject(forEntityName: "CategoryData", into: context)
                obj.setValue(name, forKey: "name")
                obj.setValue(track.rawValue, forKey: "track")
                obj.setValue(Date(), forKey: "date")
            }
        }
        saveContext()
    }

    func categories(for track: TodaiiTrack) -> [String] {
        var names: [String] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CategoryData")
            req.predicate = NSPredicate(format: "track == %@", track.rawValue)
            let rows = (try? context.fetch(req)) ?? []
            names = rows.compactMap { $0.value(forKey: "name") as? String }
        }
        if !names.contains("General") {
            names.insert("General", at: 0)
        }
        return Array(NSOrderedSet(array: names)) as? [String] ?? ["General"]
    }

    // MARK: - Search History
    func addSearchHistory(word: String, track: TodaiiTrack) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "HistoryData")
            req.predicate = NSPredicate(format: "word == %@ AND track == %@", trimmed, track.rawValue)
            let obj = (try? context.fetch(req).first) ?? NSEntityDescription.insertNewObject(forEntityName: "HistoryData", into: context)
            obj.setValue(trimmed, forKey: "word")
            obj.setValue(track.rawValue, forKey: "track")
            obj.setValue("dict", forKey: "type")
            obj.setValue(Date(), forKey: "date")
        }
        saveContext()
    }

    func recentSearches(for track: TodaiiTrack, limit: Int = 20) -> [String] {
        var list: [String] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "HistoryData")
            req.predicate = NSPredicate(format: "track == %@", track.rawValue)
            req.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
            req.fetchLimit = limit
            list = ((try? context.fetch(req)) ?? []).compactMap { $0.value(forKey: "word") as? String }
        }
        return list
    }

    // MARK: - Exam History
    func saveExamResult(examId: String, title: String, score: Int, passed: Bool, track: TodaiiTrack) {
        context.performAndWait {
            let obj = NSEntityDescription.insertNewObject(forEntityName: "HistoryTestData", into: context)
            obj.setValue(UUID().uuidString, forKey: "id")
            obj.setValue(examId, forKey: "exam_id")
            obj.setValue(track.rawValue, forKey: "track")
            obj.setValue(score, forKey: "score")
            obj.setValue(passed, forKey: "passed")
            obj.setValue(title, forKey: "history")
            obj.setValue(Date(), forKey: "created_at")
            obj.setValue(Date(), forKey: "updated_at")
        }
        recordDailyActivity(track: track, articlesDelta: 0, wordsDelta: 0, examsDelta: 1)
        saveContext()
    }

    func recentExamHistory(for track: TodaiiTrack) -> [(title: String, score: Int, passed: Bool, date: Date)] {
        var rowsOut: [(String, Int, Bool, Date)] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "HistoryTestData")
            req.predicate = NSPredicate(format: "track == %@", track.rawValue)
            req.sortDescriptors = [NSSortDescriptor(key: "created_at", ascending: false)]
            req.fetchLimit = 25
            for r in (try? context.fetch(req)) ?? [] {
                rowsOut.append((
                    (r.value(forKey: "history") as? String) ?? "Practice Exam",
                    Int((r.value(forKey: "score") as? Int64) ?? 0),
                    (r.value(forKey: "passed") as? Bool) ?? false,
                    (r.value(forKey: "created_at") as? Date) ?? Date()
                ))
            }
        }
        return rowsOut
    }

    // MARK: - Custom Reading ("My Reading" feature from Japanese 4.5.6 shared cleanly to all 4 tracks)
    func saveCustomReading(title: String, bodyText: String, track: TodaiiTrack) -> MyReadingItem {
        let item = MyReadingItem(
            id: "myreading_\(Int(Date().timeIntervalSince1970))",
            track: track,
            title: title.isEmpty ? "My Reading Passage" : title,
            bodyText: bodyText,
            createdAt: Date()
        )
        context.performAndWait {
            let obj = NSEntityDescription.insertNewObject(forEntityName: "CustomReadingData", into: context)
            obj.setValue(item.id, forKey: "id")
            obj.setValue(track.rawValue, forKey: "track")
            obj.setValue(item.title, forKey: "title")
            obj.setValue(item.bodyText, forKey: "bodyText")
            obj.setValue(item.createdAt, forKey: "createdAt")
        }
        saveContext()
        return item
    }

    func customReadings(for track: TodaiiTrack) -> [MyReadingItem] {
        var list: [MyReadingItem] = []
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "CustomReadingData")
            req.predicate = NSPredicate(format: "track == %@", track.rawValue)
            req.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
            for r in (try? context.fetch(req)) ?? [] {
                list.append(MyReadingItem(
                    id: (r.value(forKey: "id") as? String) ?? UUID().uuidString,
                    track: track,
                    title: (r.value(forKey: "title") as? String) ?? "Passage",
                    bodyText: (r.value(forKey: "bodyText") as? String) ?? "",
                    createdAt: (r.value(forKey: "createdAt") as? Date) ?? Date()
                ))
            }
        }
        return list
    }

    // MARK: - Daily Stats & Summary
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    func recordDailyActivity(track: TodaiiTrack, articlesDelta: Int, wordsDelta: Int, examsDelta: Int) {
        let dayKey = Self.dayFormatter.string(from: Date())
        context.performAndWait {
            let req = NSFetchRequest<NSManagedObject>(entityName: "DailyStudyStatData")
            req.predicate = NSPredicate(format: "dayKey == %@ AND track == %@", dayKey, track.rawValue)
            let obj = (try? context.fetch(req).first) ?? NSEntityDescription.insertNewObject(forEntityName: "DailyStudyStatData", into: context)
            obj.setValue(dayKey, forKey: "dayKey")
            obj.setValue(track.rawValue, forKey: "track")
            let curA = (obj.value(forKey: "articlesRead") as? Int64) ?? 0
            let curW = (obj.value(forKey: "wordsSaved") as? Int64) ?? 0
            let curE = (obj.value(forKey: "examsDone") as? Int64) ?? 0
            obj.setValue(curA + Int64(articlesDelta), forKey: "articlesRead")
            obj.setValue(curW + Int64(wordsDelta), forKey: "wordsSaved")
            obj.setValue(curE + Int64(examsDelta), forKey: "examsDone")
        }
        if MyUserDefault.shared.lastStreakDateString != dayKey {
            MyUserDefault.shared.lastStreakDateString = dayKey
            MyUserDefault.shared.streakCount += 1
        }
    }

    func summaryCounts(for track: TodaiiTrack? = nil) -> (read: Int, favs: Int, words: Int, exams: Int) {
        var r = 0, f = 0, w = 0, e = 0
        context.performAndWait {
            let newsReadReq = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            let newsFavReq = NSFetchRequest<NSManagedObject>(entityName: "NewsData")
            let wordReq = NSFetchRequest<NSManagedObject>(entityName: "DictWordsData")
            let examReq = NSFetchRequest<NSManagedObject>(entityName: "HistoryTestData")
            if let track = track {
                newsReadReq.predicate = NSPredicate(format: "track == %@ AND isRead == YES", track.rawValue)
                newsFavReq.predicate = NSPredicate(format: "track == %@ AND isFavorite == YES", track.rawValue)
                wordReq.predicate = NSPredicate(format: "track == %@", track.rawValue)
                examReq.predicate = NSPredicate(format: "track == %@", track.rawValue)
            } else {
                newsReadReq.predicate = NSPredicate(format: "isRead == YES")
                newsFavReq.predicate = NSPredicate(format: "isFavorite == YES")
            }
            r = (try? context.count(for: newsReadReq)) ?? 0
            f = (try? context.count(for: newsFavReq)) ?? 0
            w = (try? context.count(for: wordReq)) ?? 0
            e = (try? context.count(for: examReq)) ?? 0
        }
        return (r, f, w, e)
    }
}
