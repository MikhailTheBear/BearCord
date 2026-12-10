//
//  BearCordLiveActivityLiveActivity.swift
//  BearCordLiveActivity
//

import ActivityKit
import WidgetKit
import SwiftUI
import UIKit
import CryptoKit

// =====================================================
// AVATAR VIEW (без изменений в механике)
// =====================================================

struct BearCordAvatarView: View {

    let avatarURL: String?
    let size: CGFloat

    private let appGroupID = "group.tailsbear.bearcord"

    private func avatarFileURL() -> URL? {
        guard let avatarURL, !avatarURL.isEmpty else {
            print("❌ Widget avatarURL пустой")
            return nil
        }
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) else {
            print("❌ Widget App Group container не найден")
            print("   App Group: \(appGroupID)")
            return nil
        }

        let hash = SHA256.hash(data: Data(avatarURL.utf8))
        let hashString = hash.map { String(format: "%02x", $0) }.joined()

        let pathExtension = URL(string: avatarURL)?.pathExtension.lowercased()
        let ext = pathExtension == "png" ? "png" : "jpg"

        let directory = container.appendingPathComponent(
            "BearCordAvatars",
            isDirectory: true
        )

        return directory.appendingPathComponent("\(hashString).\(ext)")
    }

    private func loadAvatarImage() -> UIImage? {
        guard let localURL = avatarFileURL() else { return nil }

        print("🖼️ Widget avatar path:")
        print("   \(localURL.path)")

        let exists = FileManager.default.fileExists(atPath: localURL.path)
        print("🖼️ Widget avatar exists: \(exists)")

        guard exists else {
            print("❌ Widget файл аватара НЕ найден")
            return nil
        }
        guard let image = UIImage(contentsOfFile: localURL.path) else {
            print("❌ Widget не смог загрузить UIImage")
            return nil
        }

        print("✅ Widget avatar loaded")
        print("   size: \(image.size.width)x\(image.size.height)")
        return image
    }

    var body: some View {
        ZStack {
            // Более мягкий фон-заглушка с градиентом
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.18),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if let image = loadAvatarImage() {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.42, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        // Тонкая обводка для чёткости на тёмном фоне
        .overlay(
            Circle()
                .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
        )
    }
}

// =====================================================
// LIVE ACTIVITY
// =====================================================

struct BearCordLiveActivityLiveActivity: Widget {

    // Единая палитра для консистентности
    private let accent = Color(red: 0.36, green: 0.65, blue: 1.0)      // мягкий синий
    private let background = Color(red: 0.07, green: 0.08, blue: 0.10) // почти чёрный с синевой

    var body: some WidgetConfiguration {

        ActivityConfiguration(for: BearCordLiveActivityAttributes.self) { context in

            // =================================================
            // LOCK SCREEN / BANNER
            // =================================================

            HStack(spacing: 14) {

                BearCordAvatarView(
                    avatarURL: context.state.avatarURL,
                    size: 46
                )

                VStack(alignment: .leading, spacing: 4) {

                    // Верхняя строка: название чата + индикатор
                    HStack(spacing: 6) {
                        Text(context.attributes.chatName)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)

                        Circle()
                            .fill(accent)
                            .frame(width: 5, height: 5)
                    }

                    // Имя отправителя
                    Text(context.state.senderName)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    // Текст сообщения
                    Text(context.state.message)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                // Лёгкий градиент поверх системного tint
                LinearGradient(
                    colors: [background, background.opacity(0.92)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .activityBackgroundTint(background)
            .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { context in

            DynamicIsland {

                // =================================================
                // LEADING — аватар
                // =================================================

                DynamicIslandExpandedRegion(.leading) {
                    BearCordAvatarView(
                        avatarURL: context.state.avatarURL,
                        size: 40
                    )
                    .padding(.leading, 4)
                }

                // =================================================
                // TRAILING — название чата
                // =================================================

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.attributes.chatName)
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)

                        HStack(spacing: 4) {
                            Circle()
                                .fill(accent)
                                .frame(width: 5, height: 5)
                            Text("now")
                                .font(.system(.caption2, design: .rounded))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                    }
                    .padding(.trailing, 4)
                }

                // =================================================
                // BOTTOM — сообщение
                // =================================================

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {

                        Text(context.state.senderName)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(context.state.message)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
                }

            } compactLeading: {

                BearCordAvatarView(
                    avatarURL: context.state.avatarURL,
                    size: 24
                )
                .padding(.leading, 2)

            } compactTrailing: {

                Text(context.state.senderName)
                    .font(.system(.caption2, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.trailing, 2)

            } minimal: {

                BearCordAvatarView(
                    avatarURL: context.state.avatarURL,
                    size: 20
                )
            }
            .keylineTint(accent)
        }
    }
}