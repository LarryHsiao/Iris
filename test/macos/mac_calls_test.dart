import 'package:flutter_test/flutter_test.dart';
import 'package:iris/macos/mac_calls.dart';
import 'package:iris/model/samples.dart';

const _header = 'Listed by owning process:\n';
const _teams =
    '   pid 4321(MSTeams): [0x0005a1] 00:12:44 PreventUserIdleDisplaySleep '
    'named: "Microsoft Teams Call in progress"\n';
const _video =
    '   pid 900(Safari): [0x0005a2] 00:01:02 PreventUserIdleDisplaySleep '
    'named: "Video Wake Lock"\n';
const _microphone =
    '   pid 380(coreaudiod): [0x0005a3] 00:00:09 PreventUserIdleSystemSleep '
    'named: "com.apple.audio.BuiltInMicrophoneDevice.context.preventuseridlesleep '
    'input.context"\n'
    '\tCreated for PID: 777.\n';

String? _nobody(int pid) => null;

void main() {
  test('no assertions mean no call', () {
    const expected = false;
    expect(callFromAssertions(_header, _nobody).inCall, expected);
  });

  test('an assertion named for a call reports its app by label', () {
    const expected = (inCall: true, app: 'Teams', process: 'MSTeams');
    final state = callFromAssertions('$_header$_video$_teams', _nobody);
    expect((
      inCall: state.inCall,
      app: state.appName,
      process: state.processName,
    ), expected);
  });

  test('a held microphone reports the app it was opened for', () {
    const expected = (inCall: true, app: 'Zoom', process: 'zoom.us');
    final state = callFromAssertions(
      '$_header$_microphone',
      (pid) => pid == 777 ? 'zoom.us' : null,
    );
    expect((
      inCall: state.inCall,
      app: state.appName,
      process: state.processName,
    ), expected);
  });

  test('an app that is no known call app is named as it is', () {
    const expected = 'Recorder';
    final state = callFromAssertions('$_header$_microphone', (_) => 'Recorder');
    expect(state.appName, expected);
  });

  test('a held microphone whose owner is gone is no call', () {
    const expected = CallState.idle;
    expect(callFromAssertions('$_header$_microphone', _nobody), expected);
  });

  test('other assertions are no call', () {
    const expected = CallState.idle;
    expect(callFromAssertions('$_header$_video', _nobody), expected);
  });
}
