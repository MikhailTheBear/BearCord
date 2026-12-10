# BearCord calls — setup notes

## Flutter dependencies

The app now uses `flutter_webrtc` for direct 1:1 calls and `livekit_client` for group rooms. Run from the `Flutter/` directory:

```bash
flutter pub get
flutter analyze
flutter run
```

After `pub get`, run CocoaPods resolution for iOS if your Flutter toolchain does not do it automatically:

```bash
cd ios && pod install && cd ..
```

The Android manifest and iOS camera/microphone purpose strings are updated. The app asks for microphone permission for audio calls and camera permission for video calls.

## Existing server contract

The Flutter client uses the existing API and WebSocket contract from this release:

- 1:1 signalling: `type=call_signal` with `ring`, `offer`, `answer`, `ice`, `resume`, `reject`, `busy`, and `end`.
- Group call token: `GET action=livekit_token&room=<room-code>`.
- Incoming call push: existing `action=push_call` payload (`type=incoming_call`, `call_id`, `from_user_id`, `from_nick`, `from_avatar`, `media`).

No new PHP routes or SQL migrations are introduced by this Flutter change. The LiveKit token route must already be configured with the correct LiveKit URL, API key and secret on the server.

## Important Node.js call cleanup adjustment

The supplied WebSocket server currently deletes every call after two minutes without signalling activity. A healthy P2P call can remain quiet on the signalling channel for longer than that, so the server can delete its state while media is still flowing. In the 5-second cleanup loop, calculate online state before applying TTL and preserve an active call while at least one participant still has a connected WebSocket. Replace the unconditional TTL section with:

```js
updateCallOnlineState(call);

if (call.state === 'active' && (call.callerOnline || call.calleeOnline)) {
  continue;
}

if (current - call.updatedAt > CALL_TTL_MS) {
  deleteCall(callId, 'TTL');
  continue;
}
```

Keep the existing `ringing` timeout check after this block. This does not replace a TURN server: the current Flutter configuration uses public STUN only, matching the supplied web client because the configured BearCord TURN endpoint was noted as unreachable. Calls may still fail on restrictive NATs or networks until a working TURN service is configured.

## Incoming calls while the app is backgrounded

The existing FCM payload is now routed into the in-app incoming-call screen when the notification is opened, and foreground call pushes open the same screen. This is not a native CallKit / Android Telecom integration: the OS-level full-screen call experience and guaranteed wake-up ringing when the app is terminated are not included.

## Security

The internal WebSocket/API shared secret was pasted into the chat source. If that value is real and not a placeholder, rotate it in both the Node.js service and the PHP API configuration, then restart both services. Keep the replacement secret out of the Flutter app and out of public repositories.
