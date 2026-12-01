import Foundation

/// AyuGram settings, stored in the app's own UserDefaults.
///
/// Mirrors `AyuSettings` from AyuGramDesktop (`Telegram/SourceFiles/ayu/ayu_settings.h`).
/// Reads are thread-safe (UserDefaults is), so TelegramCore can consult them from any queue.
public final class AyuSettings: @unchecked Sendable {
    public static let shared = AyuSettings()

    /// Posted on the main queue after any setting changes.
    public static let didChangeNotification = Notification.Name("AyuSettingsDidChange")

    private let defaults: UserDefaults
    private let prefix = "ayugram."

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func bool(_ key: String, _ defaultValue: Bool) -> Bool {
        return self.defaults.object(forKey: self.prefix + key) as? Bool ?? defaultValue
    }

    private func setBool(_ key: String, _ value: Bool) {
        self.defaults.set(value, forKey: self.prefix + key)
        self.notifyChanged()
    }

    private func notifyChanged() {
        if Thread.isMainThread {
            NotificationCenter.default.post(name: AyuSettings.didChangeNotification, object: self)
        } else {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: AyuSettings.didChangeNotification, object: self)
            }
        }
    }

    private func string(_ key: String, _ defaultValue: String) -> String {
        return self.defaults.string(forKey: self.prefix + key) ?? defaultValue
    }

    private func setString(_ key: String, _ value: String) {
        self.defaults.set(value, forKey: self.prefix + key)
        self.notifyChanged()
    }

    // MARK: - Anti-recall and message history

    /// Keep messages that others delete, marked as deleted.
    public var saveDeletedMessages: Bool {
        get { return self.bool("saveDeletedMessages", true) }
        set { self.setBool("saveDeletedMessages", newValue) }
    }

    /// Keep previous versions of edited messages.
    public var saveMessagesHistory: Bool {
        get { return self.bool("saveMessagesHistory", true) }
        set { self.setBool("saveMessagesHistory", newValue) }
    }

    /// Also keep deleted and edited messages in chats with bots.
    public var saveForBots: Bool {
        get { return self.bool("saveForBots", false) }
        set { self.setBool("saveForBots", newValue) }
    }

    /// Copy view-once ("self-destructing") media into the AyuGram cache before it is consumed.
    public var saveViewOnceMedia: Bool {
        get { return self.bool("saveViewOnceMedia", true) }
        set { self.setBool("saveViewOnceMedia", newValue) }
    }

    /// Custom text mark shown next to the time of a deleted message. When empty, the app draws its themed trash icon.
    public var deletedMark: String {
        get { return self.string("deletedMark", "") }
        set { self.setString("deletedMark", newValue) }
    }

    /// Colour of the trash icon drawn for a deleted message. "auto" follows the date text,
    /// "accent" uses the theme accent; otherwise one of red/white/black or a "#RRGGBB" value.
    public var deletedMessageIconColor: String {
        get { return self.string("deletedMessageIconColor", "auto") }
        set { self.setString("deletedMessageIconColor", newValue) }
    }

    /// Keep channels the account was kicked from in the chat list, with their cached history.
    public var keepRemovedChannels: Bool {
        get { return self.bool("keepRemovedChannels", true) }
        set { self.setBool("keepRemovedChannels", newValue) }
    }

    /// Draw deleted messages semi-transparent.
    public var semiTransparentDeletedMessages: Bool {
        get { return self.bool("semiTransparentDeletedMessages", false) }
        set { self.setBool("semiTransparentDeletedMessages", newValue) }
    }

    // MARK: - Restrictions

    /// Ignore "restrict saving content": allow copying text, saving media and screenshots
    /// in protected chats and channels (AyuGram has this on by default).
    public var disableCopyRestrictions: Bool {
        get { return self.bool("disableCopyRestrictions", true) }
        set { self.setBool("disableCopyRestrictions", newValue) }
    }

    /// Do not load sponsored messages and sponsored search results.
    public var disableAds: Bool {
        get { return self.bool("disableAds", true) }
        set { self.setBool("disableAds", newValue) }
    }

    /// Show the user/chat ID in profiles.
    public var showPeerId: Bool {
        get { return self.bool("showPeerId", true) }
        set { self.setBool("showPeerId", newValue) }
    }

    /// Streamer mode: hide the whole app from screenshots and screen recordings.
    public var streamerMode: Bool {
        get { return self.bool("streamerMode", false) }
        set { self.setBool("streamerMode", newValue) }
    }

    // MARK: - Shadow ban

    private let shadowBanLock = NSLock()
    private var cachedShadowBanIds: Set<Int64>?

    /// Users whose messages are hidden locally in groups and channels' comments.
    public var shadowBanIds: Set<Int64> {
        self.shadowBanLock.lock()
        defer { self.shadowBanLock.unlock() }
        if let cached = self.cachedShadowBanIds {
            return cached
        }
        let stored = (self.defaults.array(forKey: self.prefix + "shadowBanIds") as? [NSNumber]) ?? []
        let value = Set(stored.map { $0.int64Value })
        self.cachedShadowBanIds = value
        return value
    }

    public func isShadowBanned(_ id: Int64) -> Bool {
        return self.shadowBanIds.contains(id)
    }

    public func setShadowBanned(_ id: Int64, _ banned: Bool) {
        var ids = self.shadowBanIds
        if banned {
            ids.insert(id)
        } else {
            ids.remove(id)
        }
        self.storeShadowBanIds(ids)
    }

    public func clearShadowBans() {
        self.storeShadowBanIds([])
    }

    private func storeShadowBanIds(_ ids: Set<Int64>) {
        self.shadowBanLock.lock()
        self.cachedShadowBanIds = ids
        self.shadowBanLock.unlock()
        self.defaults.set(ids.map { NSNumber(value: $0) }, forKey: self.prefix + "shadowBanIds")
        self.notifyChanged()
    }

    // MARK: - Removed channels

    private let removedChannelsLock = NSLock()
    private var cachedRemovedChannelIds: Set<Int64>?

    /// Channels the account was kicked from while "keep removed channels" was on.
    public var removedChannelIds: Set<Int64> {
        self.removedChannelsLock.lock()
        defer { self.removedChannelsLock.unlock() }
        if let cached = self.cachedRemovedChannelIds {
            return cached
        }
        let stored = (self.defaults.array(forKey: self.prefix + "removedChannelIds") as? [NSNumber]) ?? []
        let value = Set(stored.map { $0.int64Value })
        self.cachedRemovedChannelIds = value
        return value
    }

    public func isRemovedChannel(_ id: Int64) -> Bool {
        return self.removedChannelIds.contains(id)
    }

    public func setRemovedChannel(_ id: Int64, removed: Bool) {
        var ids = self.removedChannelIds
        let changed: Bool
        if removed {
            changed = ids.insert(id).inserted
        } else {
            changed = ids.remove(id) != nil
        }
        if changed {
            self.storeRemovedChannelIds(ids)
        }
    }

    public func clearRemovedChannels() {
        self.storeRemovedChannelIds([])
    }

    private func storeRemovedChannelIds(_ ids: Set<Int64>) {
        self.removedChannelsLock.lock()
        self.cachedRemovedChannelIds = ids
        self.removedChannelsLock.unlock()
        self.defaults.set(ids.map { NSNumber(value: $0) }, forKey: self.prefix + "removedChannelIds")
        self.notifyChanged()
    }

    // MARK: - Ghost mode

    /// Send read receipts for messages (messages.readHistory and friends).
    public var sendReadMessages: Bool {
        get { return self.bool("sendReadMessages", true) }
        set { self.setBool("sendReadMessages", newValue) }
    }

    /// Mark stories as viewed on the server.
    public var sendReadStories: Bool {
        get { return self.bool("sendReadStories", true) }
        set { self.setBool("sendReadStories", newValue) }
    }

    /// Send the "online" status.
    public var sendOnlinePackets: Bool {
        get { return self.bool("sendOnlinePackets", true) }
        set { self.setBool("sendOnlinePackets", newValue) }
    }

    /// Send "typing…" / "uploading…" activity.
    public var sendUploadProgress: Bool {
        get { return self.bool("sendUploadProgress", true) }
        set { self.setBool("sendUploadProgress", newValue) }
    }

    /// Send an "offline" status right after the app would go online.
    public var sendOfflinePacketAfterOnline: Bool {
        get { return self.bool("sendOfflinePacketAfterOnline", false) }
        set { self.setBool("sendOfflinePacketAfterOnline", newValue) }
    }

    /// Mark a chat as read after sending a message or reacting in it, even in ghost mode.
    public var markReadAfterAction: Bool {
        get { return self.bool("markReadAfterAction", true) }
        set { self.setBool("markReadAfterAction", newValue) }
    }

    /// Show the ghost mode switch in the chat list.
    public var showGhostToggleInChatList: Bool {
        get { return self.bool("showGhostToggleInChatList", true) }
        set { self.setBool("showGhostToggleInChatList", newValue) }
    }

    /// Ghost mode is on when every "send" option is off (same rule as AyuGram Desktop).
    public var isGhostModeActive: Bool {
        return !self.sendReadMessages
            && !self.sendReadStories
            && !self.sendOnlinePackets
            && !self.sendUploadProgress
            && self.sendOfflinePacketAfterOnline
    }

    public func setGhostModeActive(_ active: Bool) {
        self.defaults.set(!active, forKey: self.prefix + "sendReadMessages")
        self.defaults.set(!active, forKey: self.prefix + "sendReadStories")
        self.defaults.set(!active, forKey: self.prefix + "sendOnlinePackets")
        self.defaults.set(!active, forKey: self.prefix + "sendUploadProgress")
        self.defaults.set(active, forKey: self.prefix + "sendOfflinePacketAfterOnline")
        self.notifyChanged()
    }

    // MARK: - Temporary read bypass

    private let bypassLock = NSLock()
    private var readBypassUntil: Double = 0.0

    /// Lets read receipts through for a short moment, used by "mark read after action".
    public func allowReadReceiptsBriefly(seconds: Double = 3.0) {
        self.bypassLock.lock()
        self.readBypassUntil = Date().timeIntervalSince1970 + seconds
        self.bypassLock.unlock()
    }

    private var isReadBypassActive: Bool {
        self.bypassLock.lock()
        defer { self.bypassLock.unlock() }
        return Date().timeIntervalSince1970 < self.readBypassUntil
    }

    // MARK: - Network filter

    private static let readMessageRequests: Set<String> = [
        "messages.readHistory",
        "channels.readHistory",
        "messages.readDiscussion",
        "messages.readSavedHistory",
        "messages.readEncryptedHistory",
        "messages.readMessageContents",
        "channels.readMessageContents",
    ]

    private static let readStoryRequests: Set<String> = [
        "stories.readStories",
        "stories.incrementStoryViews",
    ]

    private static let activityRequests: Set<String> = [
        "messages.setTyping",
        "messages.setEncryptedTyping",
    ]

    /// Whether a request with this TL function name must not reach the server.
    public func shouldBlockRequest(functionName name: String) -> Bool {
        if AyuSettings.readMessageRequests.contains(name) {
            return !self.sendReadMessages && !self.isReadBypassActive
        }
        if AyuSettings.readStoryRequests.contains(name) {
            return !self.sendReadStories
        }
        if AyuSettings.activityRequests.contains(name) {
            return !self.sendUploadProgress
        }
        return false
    }
}
