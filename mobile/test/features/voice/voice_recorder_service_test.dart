import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:akwaba_mobile/features/voice/data/voice_models.dart';
import 'package:akwaba_mobile/features/voice/data/voice_recorder_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:record/record.dart';

class MockAudioRecorderPort extends Mock implements AudioRecorderPort {}

void main() {
  setUpAll(() {
    registerFallbackValue(const RecordConfig());
    registerFallbackValue(Duration.zero);
  });

  group('VoiceRecorderService', () {
    late MockAudioRecorderPort recorder;
    late Directory tempDir;
    late StreamController<Amplitude> ampController;
    late DateTime now;
    late VoiceRecorderService service;

    setUp(() async {
      recorder = MockAudioRecorderPort();
      tempDir = await Directory.systemTemp.createTemp('akwaba_voice_test_');
      ampController = StreamController<Amplitude>.broadcast();
      now = DateTime.utc(2026, 11, 28, 12, 0, 0);

      when(() => recorder.onAmplitudeChanged(any()))
          .thenAnswer((_) => ampController.stream);
      when(() => recorder.cancel()).thenAnswer((_) async {});
      when(() => recorder.dispose()).thenAnswer((_) async {});

      service = VoiceRecorderService(
        recorder: recorder,
        tempDirProvider: () async => tempDir,
        clock: () => now,
      );
    });

    tearDown(() async {
      await service.dispose();
      await ampController.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('start throws VoiceRecorderException when mic permission is denied', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => false);

      await expectLater(
        () => service.start(),
        throwsA(isA<VoiceRecorderException>()),
      );
      verifyNever(() => recorder.start(any(), path: any(named: 'path')));
    });

    test('start & stop record AAC-LC, return audio/mp4, and delete temp file', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      late String recordedPath;
      late RecordConfig capturedConfig;
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        capturedConfig = invocation.positionalArguments[0] as RecordConfig;
        recordedPath = invocation.namedArguments[#path] as String;
        await File(recordedPath).writeAsBytes(Uint8List.fromList(<int>[1, 2, 3, 4, 5]));
      });
      when(() => recorder.stop()).thenAnswer((_) async => recordedPath);

      await service.start(maxDuration: const Duration(seconds: 30));

      expect(capturedConfig.encoder, AudioEncoder.aacLc);
      expect(capturedConfig.bitRate, 64000);
      expect(capturedConfig.sampleRate, 44100);
      expect(capturedConfig.numChannels, 1);
      expect(recordedPath.endsWith('.m4a'), isTrue);

      now = now.add(const Duration(seconds: 6));
      final clip = await service.stop();

      expect(clip, isNotNull);
      expect(clip!.mimeType, 'audio/mp4');
      expect(clip.mimeType, isNot('audio/m4a'));
      expect(clip.durationSec, 6);
      expect(base64Decode(clip.base64Data), <int>[1, 2, 3, 4, 5]);
      expect(await File(recordedPath).exists(), isFalse);
    });

    test('stop rejects files larger than 4 MB and still deletes temp file', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      late String recordedPath;
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        recordedPath = invocation.namedArguments[#path] as String;
        await File(recordedPath).writeAsBytes(
          Uint8List(VoiceRecorderService.maxAudioBytes + 1),
        );
      });
      when(() => recorder.stop()).thenAnswer((_) async => recordedPath);

      await service.start();
      await expectLater(
        () => service.stop(),
        throwsA(
          isA<VoiceRecorderException>().having(
            (e) => e.message,
            'message',
            contains('4 Mo'),
          ),
        ),
      );
      expect(await File(recordedPath).exists(), isFalse);
    });

    test('auto-stops after maxDuration and emits clip on autoStopClips', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      late String recordedPath;
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        recordedPath = invocation.namedArguments[#path] as String;
        await File(recordedPath).writeAsBytes(<int>[10, 20, 30]);
      });
      when(() => recorder.stop()).thenAnswer((_) async => recordedPath);

      final completer = Completer<RecordedClip>();
      final sub = service.autoStopClips.listen(completer.complete);
      addTearDown(sub.cancel);

      await service.start(maxDuration: const Duration(milliseconds: 50));
      now = now.add(const Duration(seconds: 2));

      final clip = await completer.future.timeout(const Duration(seconds: 2));
      expect(clip.mimeType, 'audio/mp4');
      expect(service.isRecording, isFalse);
    });

    test('amplitudeStream normalizes dBFS values into 0.0..1.0', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((_) async {});

      final levels = <double>[];
      final sub = service.amplitudeStream.listen(levels.add);
      addTearDown(sub.cancel);

      await service.start();
      ampController.add(Amplitude(current: -50.0, max: 0.0));
      ampController.add(Amplitude(current: -25.0, max: 0.0));
      ampController.add(Amplitude(current: 0.0, max: 0.0));
      await Future<void>.delayed(Duration.zero);

      expect(levels, <double>[0.0, 0.5, 1.0]);
    });

    test('generateDemoVoiceClip builds valid 44-byte RIFF/WAVE 16-bit mono PCM WAV', () {
      final clip = service.generateDemoVoiceClip();
      expect(clip.mimeType, 'audio/wav');
      expect(clip.durationSec, 2);

      final bytes = base64Decode(clip.base64Data);
      expect(bytes.length, greaterThan(44));
      expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');
      expect(ascii.decode(bytes.sublist(12, 16)), 'fmt ');
      expect(ascii.decode(bytes.sublist(36, 40)), 'data');

      final data = ByteData.sublistView(bytes);
      expect(data.getUint16(20, Endian.little), 1); // PCM
      expect(data.getUint16(22, Endian.little), 1); // Mono
      expect(data.getUint32(24, Endian.little), 22050); // SampleRate
      expect(data.getUint16(34, Endian.little), 16); // BitsPerSample
      expect(data.getUint32(40, Endian.little), bytes.length - 44);
    });

    test('concurrent unawaited start() calls do not orphan temp .m4a files', () async {
      final permissionCompleter = Completer<bool>();
      var permCalls = 0;
      when(() => recorder.hasPermission(request: true)).thenAnswer((_) {
        permCalls++;
        return permCalls == 1 ? permissionCompleter.future : Future.value(true);
      });

      final createdPaths = <String>[];
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        final path = invocation.namedArguments[#path] as String;
        createdPaths.add(path);
        now = now.add(const Duration(seconds: 1));
        await File(path).writeAsBytes(Uint8List.fromList(<int>[7, 8, 9]));
      });
      when(() => recorder.stop())
          .thenAnswer((_) async => createdPaths.isEmpty ? null : createdPaths.last);

      final firstStart = service.start();
      await Future<void>.delayed(Duration.zero);
      expect(service.isStarting, isTrue);

      final secondStart = service.start();
      permissionCompleter.complete(true);
      await Future.wait(<Future<void>>[firstStart, secondStart]);

      expect(service.isStarting, isFalse);
      expect(service.isRecording, isTrue);

      final clip = await service.stop();
      expect(clip, isNotNull);
      expect(service.isRecording, isFalse);
      expect(tempDir.listSync(), isEmpty);
    });

    test('start() clears _isStarting, _activeFilePath, and _startedAt if _recorder.start() throws', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      var attempts = 0;
      late String secondPath;
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        attempts++;
        final path = invocation.namedArguments[#path] as String;
        if (attempts == 1) {
          throw StateError('mic hardware error');
        }
        secondPath = path;
        await File(path).writeAsBytes(Uint8List.fromList(<int>[1, 2, 3]));
      });
      when(() => recorder.stop()).thenAnswer((_) async => secondPath);

      await expectLater(() => service.start(), throwsStateError);
      expect(service.isStarting, isFalse);
      expect(service.isRecording, isFalse);
      expect(await service.stop(), isNull);
      expect(tempDir.listSync(), isEmpty);

      // Subsequent start() works cleanly
      await service.start();
      expect(service.isRecording, isTrue);
      final clip = await service.stop();
      expect(clip, isNotNull);
      expect(tempDir.listSync(), isEmpty);
    });

    test('cancel() while a second start() is queued aborts both starts without recording', () async {
      final permissionCompleter = Completer<bool>();
      var permCalls = 0;
      when(() => recorder.hasPermission(request: true)).thenAnswer((_) {
        permCalls++;
        return permCalls == 1 ? permissionCompleter.future : Future.value(true);
      });

      final createdPaths = <String>[];
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        final path = invocation.namedArguments[#path] as String;
        createdPaths.add(path);
        await File(path).writeAsBytes(Uint8List.fromList(<int>[4, 5, 6]));
      });
      when(() => recorder.stop())
          .thenAnswer((_) async => createdPaths.isEmpty ? null : createdPaths.last);

      final firstStart = service.start();
      await Future<void>.delayed(Duration.zero);
      expect(service.isStarting, isTrue);

      final secondStart = service.start();
      await service.cancel();

      permissionCompleter.complete(true);

      final outcomes = await Future.wait(<Future<String>>[
        firstStart.then((_) => 'ok').catchError((Object e) => 'err:$e'),
        secondStart.then((_) => 'ok').catchError((Object e) => 'err:$e'),
      ]);

      expect(outcomes[0], startsWith('err:VoiceRecorderException: Démarrage annulé.'));
      expect(outcomes[1], startsWith('err:VoiceRecorderException: Démarrage annulé.'));
      expect(service.isRecording, isFalse);
      expect(service.isStarting, isFalse);
      verifyNever(() => recorder.start(any(), path: any(named: 'path')));
      expect(tempDir.listSync(), isEmpty);

      // A new start() after cancel() succeeds normally
      await service.start();
      expect(service.isRecording, isTrue);
      final clip = await service.stop();
      expect(clip, isNotNull);
      expect(tempDir.listSync(), isEmpty);
    });

    test('concurrent start() while stop() is awaiting _recorder.stop() waits, uses unique same-ms filename, and keeps active file', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      final createdPaths = <String>[];
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        final path = invocation.namedArguments[#path] as String;
        createdPaths.add(path);
        await File(path).writeAsBytes(Uint8List.fromList(<int>[1, 2, 3, 4]));
      });

      final stopCompleter = Completer<String?>();
      var stopCalls = 0;
      when(() => recorder.stop()).thenAnswer((_) {
        stopCalls++;
        if (stopCalls == 1) {
          return stopCompleter.future;
        }
        return Future<String?>.value(createdPaths.last);
      });

      // Recording 1 (clock stays fixed on identical millisecond)
      await service.start();
      expect(createdPaths, hasLength(1));
      final firstPath = createdPaths[0];

      // Start stop() — stays in-flight awaiting _recorder.stop()
      final stopFuture = service.stop();
      await Future<void>.delayed(Duration.zero);
      expect(service.isStopping, isTrue);
      expect(service.isRecording, isFalse);

      // Concurrent start() while stop() is in-flight must wait before touching _recorder
      final secondStartFuture = service.start();
      await Future<void>.delayed(Duration.zero);
      verify(() => recorder.hasPermission(request: true)).called(1);
      verify(() => recorder.start(any(), path: any(named: 'path'))).called(1);

      // Complete first _recorder.stop(); second start proceeds with distinct sequence filename
      stopCompleter.complete(firstPath);
      final firstClip = await stopFuture;
      await secondStartFuture;

      expect(firstClip, isNotNull);
      expect(createdPaths, hasLength(2));
      final secondPath = createdPaths[1];
      expect(secondPath, isNot(equals(firstPath)));
      expect(await File(firstPath).exists(), isFalse);
      expect(await File(secondPath).exists(), isTrue);
      expect(service.isRecording, isTrue);
      expect(service.isStopping, isFalse);

      // Stop second recording cleanly
      final secondClip = await service.stop();
      expect(secondClip, isNotNull);
      expect(tempDir.listSync(), isEmpty);
    });

    test('cancel() while start() is awaiting in-flight stop() aborts the queued start', () async {
      when(() => recorder.hasPermission(request: true))
          .thenAnswer((_) async => true);

      final createdPaths = <String>[];
      when(() => recorder.start(any(), path: any(named: 'path')))
          .thenAnswer((invocation) async {
        final path = invocation.namedArguments[#path] as String;
        createdPaths.add(path);
        await File(path).writeAsBytes(Uint8List.fromList(<int>[9, 8, 7]));
      });

      final stopCompleter = Completer<String?>();
      when(() => recorder.stop()).thenAnswer((_) => stopCompleter.future);

      await service.start();
      final firstPath = createdPaths.single;

      final stopFuture = service.stop();
      await Future<void>.delayed(Duration.zero);

      final queuedStart = service.start();
      final cancelFuture = service.cancel();
      final queuedExpectation = expectLater(
        queuedStart,
        throwsA(
          isA<VoiceRecorderException>().having(
            (e) => e.message,
            'message',
            'Démarrage annulé.',
          ),
        ),
      );

      stopCompleter.complete(firstPath);

      await stopFuture;
      await cancelFuture;
      await queuedExpectation;
      verify(() => recorder.start(any(), path: any(named: 'path'))).called(1);
      expect(service.isRecording, isFalse);
      expect(tempDir.listSync(), isEmpty);
    });
  });
}
