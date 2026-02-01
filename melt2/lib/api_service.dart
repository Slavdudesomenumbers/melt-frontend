import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// Global, user-modifiable variable for the server base API route.
String apiBaseUrl = 'http://localhost:3000';

class ApiService {
  /// Sends audio file to /elevenlabs/upload endpoint to get a transcription.
  ///
  /// [audioPath] is the path to the audio file to upload.
  /// [streetAddress] is the optional street address to send with the audio.
  /// Returns the transcript string.
  Future<String> transcribeAudio(
    String audioPath, {
    String? streetAddress,
  }) async {
    final url = Uri.parse('$apiBaseUrl/elevenlabs/upload');

    var request = http.MultipartRequest('POST', url);
    request.files.add(await http.MultipartFile.fromPath('audio', audioPath));

    // Add street address if provided
    if (streetAddress != null && streetAddress.isNotEmpty) {
      request.fields['streetAddress'] = streetAddress;
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded.containsKey('transcript')) {
        return decoded['transcript'] as String;
      } else {
        throw Exception(
          'Unexpected response format from /elevenlabs/upload: ${response.body}',
        );
      }
    } else {
      throw Exception(
        'Failed to transcribe audio: ${response.statusCode} ${response.body}',
      );
    }
  }

  /// Sends transcript to /gemini/judge endpoint to check if situation is dangerous.
  ///
  /// Returns a map with 'dangerous' (bool) and 'reason' (string).
  Future<Map<String, dynamic>> judgeTranscript(String transcript) async {
    final url = Uri.parse('$apiBaseUrl/gemini/judge');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'transcript': transcript}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception(
        'Failed to judge transcript: ${response.statusCode} ${response.body}',
      );
    }
  }

  /// Sends transcript to /gemini/inform endpoint to get legal advice.
  ///
  /// Returns a map with 'information' (string) containing legal advice.
  Future<Map<String, dynamic>> getInformation(String transcript) async {
    final url = Uri.parse('$apiBaseUrl/gemini/inform');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'transcript': transcript}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception(
        'Failed to get information: ${response.statusCode} ${response.body}',
      );
    }
  }

  /// Orchestrates the full flow: Audio -> transcription -> judge -> (if dangerous) inform
  ///
  /// Returns the legal advice if dangerous, or null if not dangerous.
  Future<String?> processAudioFile(String audioPath) async {
    // 1. Transcribe audio
    final transcript = await transcribeAudio(audioPath);

    // 2. Judge if dangerous
    final judgeResponse = await judgeTranscript(transcript);

    // 3. If dangerous, get legal information
    if (judgeResponse['dangerous'] == true) {
      final infoResponse = await getInformation(transcript);
      return infoResponse['information'] as String?;
    }

    return null; // Not dangerous, no advice needed
  }
}
