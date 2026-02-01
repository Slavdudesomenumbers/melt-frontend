import 'package:url_launcher/url_launcher.dart';
import '../models/emergency_contact.dart';

/// Manages emergency contacts and sends SMS alerts
class EmergencyContactManager {
  /// Load all emergency contacts
  Future<List<EmergencyContact>> loadContacts() async {
    return await EmergencyContact.loadAll();
  }

  /// Save an emergency contact
  Future<void> saveContact(EmergencyContact contact) async {
    await contact.save();
  }

  /// Delete an emergency contact
  Future<void> deleteContact(String contactId) async {
    final contacts = await loadContacts();
    final contact = contacts.firstWhere((c) => c.id == contactId);
    await contact.delete();
  }

  /// Send emergency alert SMS to all enabled contacts
  Future<void> sendEmergencyAlert({
    required String transcript,
    required String? legalAdvice,
    required String? location,
    String? userName,
  }) async {
    final contacts = await loadContacts();
    final enabledContacts = contacts.where((c) => c.isEnabled).toList();

    if (enabledContacts.isEmpty) {
      print('EmergencyContactManager: No enabled contacts to send alerts to');
      return;
    }

    final message = _formatAlertMessage(
      transcript: transcript,
      legalAdvice: legalAdvice,
      location: location,
      userName: userName,
    );

    // Send to each enabled contact
    for (final contact in enabledContacts) {
      try {
        await _sendSms(contact.phoneNumber, message);
        print('EmergencyContactManager: Sent alert to ${contact.name}');
      } catch (e) {
        print('EmergencyContactManager: Failed to send to ${contact.name}: $e');
      }
    }
  }

  /// Format the alert message
  String _formatAlertMessage({
    required String transcript,
    required String? legalAdvice,
    required String? location,
    String? userName,
  }) {
    final name = userName ?? 'User';
    final time = DateTime.now();
    final timeStr = '${time.hour}:${time.minute.toString().padLeft(2, '0')}';

    final buffer = StringBuffer();
    buffer.writeln('🚨 EMERGENCY ALERT 🚨');
    buffer.writeln();
    buffer.writeln('$name may be in danger!');
    buffer.writeln();

    if (location != null && location.isNotEmpty) {
      buffer.writeln('📍 Location: $location');
      buffer.writeln();
    }

    // Truncate transcript if too long
    final truncatedTranscript = transcript.length > 100
        ? '${transcript.substring(0, 100)}...'
        : transcript;
    buffer.writeln('🎤 Transcript: "$truncatedTranscript"');
    buffer.writeln();

    if (legalAdvice != null && legalAdvice.isNotEmpty) {
      final truncatedAdvice = legalAdvice.length > 150
          ? '${legalAdvice.substring(0, 150)}...'
          : legalAdvice;
      buffer.writeln('⚖️ Legal Advice: $truncatedAdvice');
      buffer.writeln();
    }

    buffer.writeln('🕐 Time: $timeStr');
    buffer.writeln();
    buffer.writeln('This is an automated alert from Pocket Lawyer.');

    return buffer.toString();
  }

  /// Send SMS using url_launcher (opens SMS app)
  Future<void> _sendSms(String phoneNumber, String message) async {
    // Clean phone number
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');

    // Create SMS URL
    final uri = Uri(
      scheme: 'sms',
      path: cleanNumber,
      queryParameters: {'body': message},
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      // Try alternate format for some Android devices
      final altUri = Uri.parse(
        'sms:$cleanNumber?body=${Uri.encodeComponent(message)}',
      );
      if (await canLaunchUrl(altUri)) {
        await launchUrl(altUri);
      } else {
        throw Exception('Could not launch SMS app');
      }
    }
  }

  /// Validate phone number format
  static bool isValidPhoneNumber(String phone) {
    // Remove spaces, dashes, parentheses
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    // Check if it starts with + and has 10-15 digits
    if (cleaned.startsWith('+')) {
      return RegExp(r'^\+\d{10,15}$').hasMatch(cleaned);
    }

    // Check if it's a 10-11 digit number
    return RegExp(r'^\d{10,11}$').hasMatch(cleaned);
  }

  /// Format phone number for display
  static String formatPhoneNumber(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    if (cleaned.length == 10) {
      return '(${cleaned.substring(0, 3)}) ${cleaned.substring(3, 6)}-${cleaned.substring(6)}';
    } else if (cleaned.length == 11 && cleaned.startsWith('1')) {
      return '+1 (${cleaned.substring(1, 4)}) ${cleaned.substring(4, 7)}-${cleaned.substring(7)}';
    } else if (cleaned.startsWith('+') && cleaned.length >= 11) {
      return cleaned;
    }

    return phone;
  }
}
