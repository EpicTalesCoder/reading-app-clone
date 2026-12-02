import CoreData

// Port of CoreData 23.mom (Japanese), CoreData 15.mom (English), CoreData 14.mom (Chinese/Korean)
// Evidence: Merged 15-entity programmatic NSManagedObjectModel adding `track` partition attribute.
enum CoreDataSchema {
    static let entityNames: [String] = [
        "NewsData",
        "ValueData",
        "ResultDetailData",
        "ContentData",
        "LevelWordsData",
        "DictWordsData",
        "CategoryData",
        "HistoryData",
        "HistoryTestData",
        "HistoryVideoData",
        "JLPTData",
        "JLPTLastData",
        "PodcastFeedData",
        "CustomReadingData",
        "DailyStudyStatData"
    ]

    static func buildModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        func attr(_ name: String, _ type: NSAttributeType) -> NSAttributeDescription {
            let d = NSAttributeDescription()
            d.name = name
            d.attributeType = type
            d.isOptional = true
            return d
        }

        func entity(_ name: String, _ attrs: [NSAttributeDescription]) -> NSEntityDescription {
            let e = NSEntityDescription()
            e.name = name
            e.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
            e.properties = attrs
            return e
        }

        let newsData = entity("NewsData", [
            attr("id", .stringAttributeType),
            attr("track", .stringAttributeType),
            attr("isFavorite", .booleanAttributeType),
            attr("isRead", .booleanAttributeType),
            attr("isSearched", .booleanAttributeType),
            attr("key", .stringAttributeType),
            attr("level", .stringAttributeType),
            attr("readAt", .dateAttributeType),
            attr("valueData", .stringAttributeType)
        ])

        let valueData = entity("ValueData", [
            attr("id", .stringAttributeType),
            attr("track", .stringAttributeType),
            attr("title", .stringAttributeType),
            attr("desc", .stringAttributeType),
            attr("body", .stringAttributeType),
            attr("textmore", .stringAttributeType),
            attr("audio", .stringAttributeType),
            attr("video", .stringAttributeType),
            attr("image", .stringAttributeType),
            attr("level", .stringAttributeType),
            attr("link", .stringAttributeType),
            attr("source", .stringAttributeType),
            attr("views", .integer64AttributeType),
            attr("marks", .stringAttributeType),
            attr("levelwords", .stringAttributeType),
            attr("jlpt", .stringAttributeType)
        ])

        let resultDetailData = entity("ResultDetailData", [
            attr("id", .stringAttributeType),
            attr("track", .stringAttributeType),
            attr("title", .stringAttributeType),
            attr("desc", .stringAttributeType),
            attr("content", .stringAttributeType),
            attr("level", .stringAttributeType),
            attr("levelWords", .stringAttributeType),
            attr("link", .stringAttributeType),
            attr("nameLink", .stringAttributeType),
            attr("pubDate", .stringAttributeType),
            attr("rev", .stringAttributeType),
            attr("type", .stringAttributeType),
            attr("views", .integer64AttributeType)
        ])

        let contentData = entity("ContentData", [
            attr("track", .stringAttributeType),
            attr("audio", .stringAttributeType),
            attr("image", .stringAttributeType),
            attr("marks", .stringAttributeType),
            attr("resultDetail", .stringAttributeType),
            attr("textbody", .stringAttributeType),
            attr("textmore", .stringAttributeType),
            attr("video", .stringAttributeType)
        ])

        let levelWordsData = entity("LevelWordsData", [
            attr("track", .stringAttributeType),
            attr("one", .integer64AttributeType),
            attr("two", .integer64AttributeType),
            attr("three", .integer64AttributeType),
            attr("four", .integer64AttributeType),
            attr("five", .integer64AttributeType),
            attr("unknown", .integer64AttributeType),
            attr("resultDetail", .stringAttributeType)
        ])

        let dictWordsData = entity("DictWordsData", [
            attr("track", .stringAttributeType),
            attr("word", .stringAttributeType),
            attr("phonetic", .stringAttributeType),
            attr("mean", .stringAttributeType),
            attr("note", .stringAttributeType),
            attr("category", .stringAttributeType),
            attr("level", .stringAttributeType),
            attr("kind", .stringAttributeType),
            attr("tagColor", .stringAttributeType),
            attr("type", .stringAttributeType),
            attr("isFavorite", .booleanAttributeType),
            attr("remember", .booleanAttributeType),
            attr("date", .dateAttributeType),
            attr("dirty", .booleanAttributeType),
            attr("deleteFlag", .booleanAttributeType),
            attr("server_key", .stringAttributeType),
            attr("server_key_category", .stringAttributeType),
            attr("sync_timestamp", .doubleAttributeType),
            attr("update_timestamp", .doubleAttributeType)
        ])

        let categoryData = entity("CategoryData", [
            attr("track", .stringAttributeType),
            attr("name", .stringAttributeType),
            attr("date", .dateAttributeType),
            attr("dirty", .booleanAttributeType),
            attr("deleteFlag", .booleanAttributeType),
            attr("server_key", .stringAttributeType),
            attr("sync_timestamp", .doubleAttributeType),
            attr("update_timestamp", .doubleAttributeType)
        ])

        let historyData = entity("HistoryData", [
            attr("track", .stringAttributeType),
            attr("word", .stringAttributeType),
            attr("type", .stringAttributeType),
            attr("date", .dateAttributeType)
        ])

        let historyTestData = entity("HistoryTestData", [
            attr("track", .stringAttributeType),
            attr("id", .stringAttributeType),
            attr("exam_id", .stringAttributeType),
            attr("score", .integer64AttributeType),
            attr("passed", .booleanAttributeType),
            attr("history", .stringAttributeType),
            attr("user_id", .stringAttributeType),
            attr("token", .stringAttributeType),
            attr("created_at", .dateAttributeType),
            attr("updated_at", .dateAttributeType)
        ])

        let historyVideoData = entity("HistoryVideoData", [
            attr("track", .stringAttributeType),
            attr("id", .stringAttributeType),
            attr("type", .stringAttributeType),
            attr("json", .stringAttributeType),
            attr("date", .dateAttributeType)
        ])

        let jlptData = entity("JLPTData", [
            attr("track", .stringAttributeType),
            attr("id", .stringAttributeType),
            attr("title", .stringAttributeType),
            attr("level", .stringAttributeType),
            attr("categoryId", .stringAttributeType),
            attr("content", .stringAttributeType),
            attr("audio", .stringAttributeType),
            attr("cover", .stringAttributeType),
            attr("json", .stringAttributeType),
            attr("jsonDefault", .stringAttributeType),
            attr("key", .stringAttributeType),
            attr("lessonGroupId", .stringAttributeType),
            attr("tag", .stringAttributeType),
            attr("isSubmit", .booleanAttributeType),
            attr("premium", .booleanAttributeType),
            attr("date", .dateAttributeType)
        ])

        let jlptLastData = entity("JLPTLastData", [
            attr("track", .stringAttributeType),
            attr("id", .stringAttributeType),
            attr("lastScore", .integer64AttributeType),
            attr("isPassed", .booleanAttributeType),
            attr("didPost", .booleanAttributeType),
            attr("date", .dateAttributeType)
        ])

        let podcastFeedData = entity("PodcastFeedData", [
            attr("track", .stringAttributeType),
            attr("identifier", .stringAttributeType),
            attr("title", .stringAttributeType),
            attr("author", .stringAttributeType),
            attr("summary", .stringAttributeType),
            attr("content", .stringAttributeType),
            attr("duration", .stringAttributeType),
            attr("link", .stringAttributeType),
            attr("date", .dateAttributeType)
        ])

        let customReadingData = entity("CustomReadingData", [
            attr("id", .stringAttributeType),
            attr("track", .stringAttributeType),
            attr("title", .stringAttributeType),
            attr("bodyText", .stringAttributeType),
            attr("createdAt", .dateAttributeType)
        ])

        let dailyStudyStatData = entity("DailyStudyStatData", [
            attr("dayKey", .stringAttributeType),
            attr("track", .stringAttributeType),
            attr("articlesRead", .integer64AttributeType),
            attr("wordsSaved", .integer64AttributeType),
            attr("examsDone", .integer64AttributeType)
        ])

        model.entities = [
            newsData,
            valueData,
            resultDetailData,
            contentData,
            levelWordsData,
            dictWordsData,
            categoryData,
            historyData,
            historyTestData,
            historyVideoData,
            jlptData,
            jlptLastData,
            podcastFeedData,
            customReadingData,
            dailyStudyStatData
        ]
        return model
    }
}
