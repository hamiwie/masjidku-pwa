import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

/// WhatsApp integration service with multi-recipient support
class WhatsAppService {
  static final WhatsAppService _instance = WhatsAppService._internal();
  static WhatsAppService get instance => _instance;
  
  WhatsAppService._internal();
  
  // Admin phone numbers (can be configured per masjid)
  final List<String> _adminPhoneNumbers = [
    '60123456789', // Primary admin
    '60198765432', // Secondary admin
  ];
  
  /// Send message to specific phone number
  Future<bool> sendMessage({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      // Clean phone number (remove spaces, dashes, etc.)
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
      
      // Ensure Malaysian format
      String formattedNumber = cleanNumber;
      if (formattedNumber.startsWith('0')) {
        formattedNumber = '6$formattedNumber';
      } else if (!formattedNumber.startsWith('60')) {
        formattedNumber = '60$formattedNumber';
      }
      
      // Create WhatsApp URL
      final whatsappUrl = Uri.parse(
        'https://wa.me/$formattedNumber?text=${Uri.encodeComponent(message)}'
      );
      
      // Check if WhatsApp is available
      if (await canLaunchUrl(whatsappUrl)) {
        await launchUrl(
          whatsappUrl,
          mode: LaunchMode.externalApplication,
        );
        return true;
      } else {
        // Fallback to regular WhatsApp scheme
        final whatsappScheme = Uri.parse(
          'whatsapp://send?phone=$formattedNumber&text=${Uri.encodeComponent(message)}'
        );
        
        if (await canLaunchUrl(whatsappScheme)) {
          await launchUrl(
            whatsappScheme,
            mode: LaunchMode.externalApplication,
          );
          return true;
        }
      }
      
      return false;
    } catch (e) {
      print('Error sending WhatsApp message: $e');
      return false;
    }
  }
  
  /// Broadcast message to all admin numbers
  Future<bool> broadcastMessage(String message) async {
    // Try to send to first admin
    for (final phoneNumber in _adminPhoneNumbers) {
      final success = await sendMessage(
        phoneNumber: phoneNumber,
        message: message,
      );
      
      if (success) {
        return true;
      }
    }
    
    return false;
  }
  
  /// Share message via system share sheet
  Future<void> shareText(String text) async {
    await Share.share(text);
  }
  
  /// Check if WhatsApp is installed
  Future<bool> isWhatsAppInstalled() async {
    try {
      // Check multiple WhatsApp URLs
      final urls = [
        'whatsapp://send',
        'https://wa.me/',
      ];
      
      for (final url in urls) {
        if (await canLaunchUrl(Uri.parse(url))) {
          return true;
        }
      }
      
      return false;
    } catch (e) {
      return false;
    }
  }
  
  /// Generate formatted registration message
  String generateRegistrationMessage(Map<String, String> data) {
    final buffer = StringBuffer();
    
    buffer.writeln('🕌 *PENDAFTARAN ANAK QARIAH*');
    buffer.writeln('');
    
    data.forEach((key, value) {
      if (value.isNotEmpty) {
        buffer.writeln('*$key:* $value');
      }
    });
    
    buffer.writeln('');
    buffer.writeln('_Dihantar melalui aplikasi MasjidKu_');
    buffer.writeln('_${DateTime.now()}_');
    
    return buffer.toString();
  }
  
  /// Generate formatted complaint message
  String generateComplaintMessage(Map<String, String> data) {
    final buffer = StringBuffer();
    
    buffer.writeln('📢 *ADUAN & MAKLUM BALAS*');
    buffer.writeln('');
    
    data.forEach((key, value) {
      if (value.isNotEmpty) {
        buffer.writeln('*$key:* $value');
      }
    });
    
    buffer.writeln('');
    buffer.writeln('_Dihantar melalui aplikasi MasjidKu_');
    buffer.writeln('_${DateTime.now()}_');
    
    return buffer.toString();
  }
  
  /// Generate formatted announcement message
  String generateAnnouncementMessage(Map<String, String> data) {
    final buffer = StringBuffer();
    
    buffer.writeln('📢 *PENGUMUMAN MASJID*');
    buffer.writeln('');
    
    data.forEach((key, value) {
      if (value.isNotEmpty) {
        buffer.writeln('*$key:* $value');
      }
    });
    
    buffer.writeln('');
    buffer.writeln('_Dihantar melalui aplikasi MasjidKu_');
    buffer.writeln('_${DateTime.now()}_');
    
    return buffer.toString();
  }
  
  /// Update admin phone numbers
  void updateAdminNumbers(List<String> phoneNumbers) {
    _adminPhoneNumbers.clear();
    _adminPhoneNumbers.addAll(phoneNumbers);
  }
  
  /// Get current admin numbers
  List<String> get adminNumbers => List.unmodifiable(_adminPhoneNumbers);
}