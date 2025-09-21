import 'dart:io';

/// Simplified project restructuring orchestrator
/// Avoids complex RegExp patterns for maximum compatibility
void main() async {
  print('🏗️  MasjidKu Project Restructuring Orchestrator (Simplified)');
  print('=' * 50);
  
  final restructurer = SimpleProjectRestructurer();
  await restructurer.execute();
}

class SimpleProjectRestructurer {
  // File mapping architecture
  final Map<String, String> fileMapping = {
    // Core services
    'lib/storage_service.dart': 'lib/core/services/storage_service.dart',
    'lib/whatsapp_service.dart': 'lib/core/services/whatsapp_service.dart',
    'lib/qariah_service.dart': 'lib/core/services/qariah_service.dart',
    'lib/pengumuman_service.dart': 'lib/core/services/pengumuman_service.dart',
    'lib/kuliah_service.dart': 'lib/core/services/kuliah_service.dart',
    'lib/media_service.dart': 'lib/core/services/media_service.dart',
    
    // Core models
    'lib/models.dart': 'lib/core/models/models.dart',
    
    // UI screens
    'lib/home.dart': 'lib/ui/screens/home.dart',
    'lib/qariah_screen.dart': 'lib/ui/screens/qariah/qariah_screen.dart',
    'lib/pengumuman_screen.dart': 'lib/ui/screens/pengumuman/pengumuman_screen.dart',
    'lib/kuliah_screen.dart': 'lib/ui/screens/kuliah/kuliah_screen.dart',
    'lib/galeri_screen.dart': 'lib/ui/screens/galeri/galeri_screen.dart',
    'lib/borang_screen.dart': 'lib/ui/screens/borang/borang_screen.dart',
  };

  Future<void> execute() async {
    try {
      print('\n📋 Pre-flight checks...');
      await _validateEnvironment();
      
      print('\n📁 Creating directory structure...');
      await _createDirectories();
      
      print('\n📦 Migrating files...');
      await _migrateFiles();
      
      print('\n🔧 Updating imports...');
      await _updateImports();
      
      print('\n🧹 Cleaning up...');
      await _cleanup();
      
      print('\n✅ Restructuring completed successfully!');
      print('📁 Your project now follows professional Flutter architecture.');
      
    } catch (e) {
      print('\n❌ Error: $e');
      print('💡 Try running with administrator privileges or check file permissions.');
    }
  }

  Future<void> _validateEnvironment() async {
    final libDir = Directory('lib');
    if (!await libDir.exists()) {
      throw 'lib directory not found. Are you in the project root?';
    }
    
    final mainFile = File('lib/main.dart');
    if (!await mainFile.exists()) {
      throw 'main.dart not found. Is this a Flutter project?';
    }
    
    print('  ✓ Flutter project detected');
  }

  Future<void> _createDirectories() async {
    final dirs = [
      'lib/core',
      'lib/core/models',
      'lib/core/services',
      'lib/core/constants',
      'lib/ui',
      'lib/ui/screens',
      'lib/ui/screens/qariah',
      'lib/ui/screens/pengumuman',
      'lib/ui/screens/kuliah',
      'lib/ui/screens/galeri',
      'lib/ui/screens/borang',
      'lib/ui/widgets',
    ];
    
    for (final dir in dirs) {
      final directory = Directory(dir);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
        print('  ✓ Created: $dir');
      }
    }
  }

  Future<void> _migrateFiles() async {
    for (final entry in fileMapping.entries) {
      final source = File(entry.key);
      final dest = File(entry.value);
      
      if (await source.exists()) {
        // Read content
        final content = await source.readAsString();
        
        // Write to new location
        await dest.parent.create(recursive: true);
        await dest.writeAsString(content);
        
        print('  ✓ Moved: ${entry.key} → ${entry.value}');
      } else {
        print('  ⚠ Skipped: ${entry.key} (not found)');
      }
    }
  }

  Future<void> _updateImports() async {
    // Update main.dart
    await _updateFileImports('lib/main.dart', {
      'import \'storage_service.dart\';': 'import \'core/services/storage_service.dart\';',
      'import \'home.dart\';': 'import \'ui/screens/home.dart\';',
    });
    
    // Update home.dart
    await _updateFileImports('lib/ui/screens/home.dart', {
      'import \'qariah_screen.dart\';': 'import \'qariah/qariah_screen.dart\';',
      'import \'pengumuman_screen.dart\';': 'import \'pengumuman/pengumuman_screen.dart\';',
      'import \'kuliah_screen.dart\';': 'import \'kuliah/kuliah_screen.dart\';',
      'import \'galeri_screen.dart\';': 'import \'galeri/galeri_screen.dart\';',
      'import \'borang_screen.dart\';': 'import \'borang/borang_screen.dart\';',
    });
    
    // Update screen files
    final screenFiles = [
      'lib/ui/screens/qariah/qariah_screen.dart',
      'lib/ui/screens/pengumuman/pengumuman_screen.dart',
      'lib/ui/screens/kuliah/kuliah_screen.dart',
      'lib/ui/screens/galeri/galeri_screen.dart',
      'lib/ui/screens/borang/borang_screen.dart',
    ];
    
    for (final filePath in screenFiles) {
      await _updateFileImports(filePath, {
        'import \'../models.dart\';': 'import \'../../../core/models/models.dart\';',
        'import \'../services/': 'import \'../../../core/services/',
        'import \'models.dart\';': 'import \'../../../core/models/models.dart\';',
        'import \'qariah_service.dart\';': 'import \'../../../core/services/qariah_service.dart\';',
        'import \'pengumuman_service.dart\';': 'import \'../../../core/services/pengumuman_service.dart\';',
        'import \'kuliah_service.dart\';': 'import \'../../../core/services/kuliah_service.dart\';',
        'import \'media_service.dart\';': 'import \'../../../core/services/media_service.dart\';',
        'import \'whatsapp_service.dart\';': 'import \'../../../core/services/whatsapp_service.dart\';',
        'import \'storage_service.dart\';': 'import \'../../../core/services/storage_service.dart\';',
      });
    }
    
    // Update service files
    final serviceFiles = [
      'lib/core/services/qariah_service.dart',
      'lib/core/services/pengumuman_service.dart',
      'lib/core/services/kuliah_service.dart',
      'lib/core/services/media_service.dart',
    ];
    
    for (final filePath in serviceFiles) {
      await _updateFileImports(filePath, {
        'import \'models.dart\';': 'import \'../models/models.dart\';',
        'import \'storage_service.dart\';': 'import \'storage_service.dart\';',
        'import \'../models.dart\';': 'import \'../models/models.dart\';',
      });
    }
  }

  Future<void> _updateFileImports(String filePath, Map<String, String> replacements) async {
    final file = File(filePath);
    if (!await file.exists()) return;
    
    var content = await file.readAsString();
    var modified = false;
    
    for (final entry in replacements.entries) {
      if (content.contains(entry.key)) {
        content = content.replaceAll(entry.key, entry.value);
        modified = true;
      }
    }
    
    if (modified) {
      await file.writeAsString(content);
      print('  ✓ Updated imports: $filePath');
    }
  }

  Future<void> _cleanup() async {
    // Delete old files only if they were successfully moved
    for (final sourcePath in fileMapping.keys) {
      final source = File(sourcePath);
      final dest = File(fileMapping[sourcePath]!);
      
      if (await source.exists() && await dest.exists()) {
        await source.delete();
        print('  ✓ Cleaned: $sourcePath');
      }
    }
    
    // Generate README
    final readme = '''# MasjidKu - Mosque Management System

## 📁 Project Structure

```
lib/
├── main.dart                 # App entry point
├── core/                     # Business logic
│   ├── models/              # Data models
│   └── services/            # Services
└── ui/                      # User interface
    ├── screens/             # Screen widgets
    └── widgets/             # Reusable widgets
```

## 🚀 Quick Start

```bash
flutter pub get
flutter run
```

## ✨ Features

- Member Directory (CSV)
- Announcements
- Lecture Schedule
- Media Gallery
- Forms & Complaints
- WhatsApp Integration

Built with ❤️ for mosque management.
''';
    
    await File('README.md').writeAsString(readme);
    print('  ✓ Generated README.md');
  }
}

// Execute: dart organize_simple.dart