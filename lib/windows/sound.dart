import 'dart:ffi';

import 'native.dart';

typedef _MessageBeepNative = Int32 Function(Uint32);
typedef _MessageBeep = int Function(int);

/// `MB_ICONASTERISK`: the user's "Asterisk" system sound.
const _asteriskSound = 0x40;

/// Plays the Windows "Asterisk" system sound. `MessageBeep` queues the sound
/// and returns at once; a failure is silent, never thrown.
void playAlert() {
  try {
    user32.lookupFunction<_MessageBeepNative, _MessageBeep>('MessageBeep')(
      _asteriskSound,
    );
  } catch (_) {
    // No sound is the neutral outcome.
  }
}
