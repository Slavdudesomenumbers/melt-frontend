import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Simplified AudioBufferManager that continuously records to a single file
/// When extraction is requested, it stops recording, returns the file, and starts a new recording
class AudioBufferManager {
  final AudioRecorder _recorder = AudioRecorder();

  String? _currentRecordingPath;
  bool _isRecording = false;
  DateTime? _recordingStartTime;

  /// Get whether recording is active
  bool get isRecording => _isRecording;

  /// Get recording duration in seconds
  int get recordingDurationSeconds {
    if (_recordingStartTime == null) return 0;
    return DateTime.now().difference(_recordingStartTime!).inSeconds;
  }

  /// Get number of segments (for UI compatibility)
  int get segmentCount => (recordingDurationSeconds / 5).floor().clamp(0, 12);

  /// Get current recording path
  String? get currentRecordingPath => _currentRecordingPath;

  /// Initialize the buffer manager
  Future<void> initialize() async {
    final tempDir = await getTemporaryDirectory();
    final bufferDir = Directory('${tempDir.path}/audio_buffer');

    if (!await bufferDir.exists()) {
      await bufferDir.create(recursive: true);
    }

    print('AudioBufferManager: Initialized at ${bufferDir.path}');
  }

  /// Start continuous recording
  Future<void> startContinuousRecording() async {
    if (_isRecording) {
      print('AudioBufferManager: Already recording');
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();

      // Ensure buffer directory exists
      final bufferDir = Directory('${tempDir.path}/audio_buffer');
      if (!await bufferDir.exists()) {
        await bufferDir.create(recursive: true);
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      _currentRecordingPath = '${bufferDir.path}/recording_$timestamp.m4a';

      // Configure and start recording
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: _currentRecordingPath!,
      );

      _isRecording = true;
      _recordingStartTime = DateTime.now();

      print('AudioBufferManager: Started recording to $_currentRecordingPath');
    } catch (e) {
      print('AudioBufferManager: Failed to start recording: $e');
      _isRecording = false;
      rethrow;
    }
  }

  /// Stop continuous recording
  Future<void> stopContinuousRecording() async {
    if (!_isRecording) {
      print('AudioBufferManager: Not recording');
      return;
    }

    try {
      await _recorder.stop();
      _isRecording = false;
      _recordingStartTime = null;
      print('AudioBufferManager: Stopped recording');
    } catch (e) {
      print('AudioBufferManager: Failed to stop recording: $e');
      rethrow;
    }
  }

  /// Extract the buffered audio and restart recording
  /// Returns the path to the extracted audio file
  Future<String> extractBuffer() async {
    if (!_isRecording || _currentRecordingPath == null) {
      throw Exception('No active recording to extract');
    }

    final oldPath = _currentRecordingPath!;

    // Stop current recording
    await _recorder.stop();
    _isRecording = false;

    // Start a new recording immediately
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    _currentRecordingPath =
        '${tempDir.path}/audio_buffer/recording_$timestamp.m4a';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: _currentRecordingPath!,
    );

    _isRecording = true;
    _recordingStartTime = DateTime.now();

    print('AudioBufferManager: Extracted buffer: $oldPath');
    print('AudioBufferManager: Started new recording: $_currentRecordingPath');

    return oldPath;
  }

  /// Cleanup old recordings
  Future<void> cleanup() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final bufferDir = Directory('${tempDir.path}/audio_buffer');

      if (await bufferDir.exists()) {
        final files = bufferDir.listSync();
        for (final file in files) {
          if (file is File && file.path != _currentRecordingPath) {
            await file.delete();
          }
        }
      }

      print('AudioBufferManager: Cleaned up old recordings');
    } catch (e) {
      print('AudioBufferManager: Cleanup failed: $e');
    }
  }

  /// Dispose and release resources
  Future<void> dispose() async {
    try {
      if (_isRecording) {
        await _recorder.stop();
      }
      await _recorder.dispose();
      await cleanup();
      print('AudioBufferManager: Disposed');
    } catch (e) {
      print('AudioBufferManager: Dispose failed: $e');
    }
  }
}
