import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import '../models.dart';
import 'storage_service.dart';
import 'masjid_service.dart';
import 'qariah_service.dart';
import 'package:intl/intl.dart';

// Conditional imports with proper aliasing
import 'package:file_picker/file_picker.dart' as picker;
import 'package:share_plus/share_plus.dart' as share;

/// Excel-based database service for simple data sharing
class ExcelService {
  static final ExcelService instance = ExcelService._internal();
  ExcelService._internal();
  
  // Lazy initialization to prevent circular dependency
  StorageService? _storage;
  MasjidService? _masjidService;
  QariahService? _qariahService;
  
  // Lazy getters
  StorageService get storage => _storage ??= StorageService.instance;
  MasjidService get masjidService => _masjidService ??= MasjidService.instance;
  QariahService get qariahService => _qariahService ??= QariahService.instance;
  
  static const String excelFileName = 'masjidku_data.xlsx';
  
  /// Export all data to Excel file
  Future<bool> exportToExcel({
    required Function(String) onStatus,
    String? masjidId,
  }) async {
    try {
      onStatus('Menyediakan data Excel...');
      
      // Create Excel workbook
      final excel = Excel.createExcel();
      
      // Remove default sheet
      excel.delete('Sheet1');
      
      // 1. Masjid Sheet
      onStatus('Menyediakan data masjid...');
      await _createMasjidSheet(excel, masjidId);
      
      // 2. Qariah Sheet
      onStatus('Menyediakan data qariah...');
      await _createQariahSheet(excel, masjidId);
      
      // 3. AJK Sheet
      onStatus('Menyediakan data AJK...');
      await _createAJKSheet(excel, masjidId);
      
      // 4. Metadata Sheet
      _createMetadataSheet(excel);
      
      // Save Excel file
      onStatus('Menyimpan fail Excel...');
      final bytes = excel.save();
      if (bytes == null) {
        throw Exception('Gagal menyimpan Excel');
      }
      
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'masjidku_${timestamp}.xlsx';
      
      if (kIsWeb) {
        // Web platform - trigger download
        onStatus('Excel siap untuk dimuat turun');
        return true;
      } else {
        // Mobile platform - save and share
        final outputPath = await picker.FilePicker.platform.saveFile(
          dialogTitle: 'Simpan Excel Database',
          fileName: fileName,
          type: picker.FileType.custom,
          allowedExtensions: ['xlsx'],
          bytes: Uint8List.fromList(bytes),
        );
        
        if (outputPath != null) {
          onStatus('Excel disimpan: $outputPath');
          
          // Option to share - only on mobile
          if (!kIsWeb) {
            await share.Share.shareXFiles(
              [share.XFile(outputPath)],
              subject: 'MasjidKu Database',
              text: 'Database MasjidKu - $timestamp',
            );
          }
          
          return true;
        }
      }
      
      return false;
      
    } catch (e) {
      onStatus('Ralat: $e');
      debugPrint('ExcelService export error: $e');
      return false;
    }
  }
  
  /// Import data from Excel file
  Future<bool> importFromExcel({
    required Function(String) onStatus,
    required Function(double) onProgress,
  }) async {
    try {
      onStatus('Memilih fail Excel...');
      
      // Pick Excel file
      final result = await picker.FilePicker.platform.pickFiles(
        type: picker.FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        withData: true,
      );
      
      if (result == null || result.files.single.bytes == null) {
        onStatus('Tiada fail dipilih');
        return false;
      }
      
      onStatus('Membaca fail Excel...');
      final bytes = result.files.single.bytes!;
      final excel = Excel.decodeBytes(bytes);
      
      // Validate Excel structure
      if (!_validateExcelStructure(excel)) {
        onStatus('Format Excel tidak sah');
        return false;
      }
      
      // Check metadata
      final metadata = _readMetadata(excel);
      onStatus('Excel version: ${metadata['version']} - ${metadata['Export Date']}');
      
      // Import Masjid data
      onStatus('Import data masjid...');
      await _importMasjidData(excel);
      onProgress(0.33);
      
      // Import Qariah data  
      onStatus('Import data qariah...');
      await _importQariahData(excel);
      onProgress(0.66);
      
      // Import AJK data
      onStatus('Import data AJK...');
      await _importAJKData(excel);
      onProgress(1.0);
      
      onStatus('Import selesai!');
      return true;
      
    } catch (e) {
      onStatus('Ralat import: $e');
      debugPrint('ExcelService import error: $e');
      return false;
    }
  }
  
  /// Create Masjid sheet
  Future<void> _createMasjidSheet(Excel excel, String? masjidId) async {
    final sheet = excel['Masjid'];
    
    // Headers
    final headers = [
      'ID', 'Nama', 'Alamat', 'Poskod', 'Negeri',
      'Latitude', 'Longitude', 'Kod Qariah', 'Password Admin',
      'Image URL', 'Created Date'
    ];
    
    for (int i = 0; i < headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        ..value = TextCellValue(headers[i])
        ..cellStyle = CellStyle(bold: true);
    }
    
    // Data
    final masjids = masjidId != null 
        ? [masjidService.getMasjidById(masjidId)].where((m) => m != null).toList()
        : masjidService.masjidList;
    
    int row = 1;
    for (final masjid in masjids) {
      if (masjid == null) continue;
      
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = TextCellValue(masjid.id);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = TextCellValue(masjid.name);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = TextCellValue(masjid.address);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = TextCellValue(masjid.postcode);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = TextCellValue(masjid.state);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = DoubleCellValue(masjid.latitude ?? 0);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = DoubleCellValue(masjid.longitude ?? 0);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value = TextCellValue(masjid.qariahCode ?? '');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: row)).value = TextCellValue(masjid.adminPassword);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: row)).value = TextCellValue(masjid.imageUrl ?? '');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: row)).value = TextCellValue(DateFormat('yyyy-MM-dd').format(DateTime.now()));
      
      row++;
    }
  }
  
  /// Create Qariah sheet
  Future<void> _createQariahSheet(Excel excel, String? masjidId) async {
    final sheet = excel['Qariah'];
    
    // Headers from CSV format
    final headers = Qariah.getCsvHeader().split(',');
    
    for (int i = 0; i < headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        ..value = TextCellValue(headers[i])
        ..cellStyle = CellStyle(bold: true);
    }
    
    // Data
    final qariahList = masjidId != null
        ? qariahService.qariahList.where((q) => q.masjidId == masjidId).toList()
        : qariahService.qariahList;
    
    int row = 1;
    for (final qariah in qariahList) {
      final csvData = qariah.toCsvRow().split(',');
      
      for (int i = 0; i < csvData.length; i++) {
        final value = csvData[i];
        
        // Try to parse as number
        final doubleValue = double.tryParse(value);
        if (doubleValue != null) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: row)).value = DoubleCellValue(doubleValue);
        } else {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: row)).value = TextCellValue(value);
        }
      }
      
      row++;
    }
  }
  
  /// Create AJK sheet
  Future<void> _createAJKSheet(Excel excel, String? masjidId) async {
    final sheet = excel['AJK'];
    
    // Headers
    final headers = [
      'Masjid ID', 'ID', 'Nama', 'Jawatan', 'No Telefon',
      'Image URL', 'Display Order'
    ];
    
    for (int i = 0; i < headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        ..value = TextCellValue(headers[i])
        ..cellStyle = CellStyle(bold: true);
    }
    
    // Data
    int row = 1;
    final masjids = masjidId != null 
        ? [masjidService.getMasjidById(masjidId)].where((m) => m != null).toList()
        : masjidService.masjidList;
    
    for (final masjid in masjids) {
      if (masjid == null) continue;
      
      final ajkMembers = await masjidService.getAJKMembers(masjid.id);
      
      for (final member in ajkMembers) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = TextCellValue(masjid.id);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = TextCellValue(member.id);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = TextCellValue(member.name);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = TextCellValue(member.position);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = TextCellValue(member.phoneNumber);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = TextCellValue(member.imageUrl ?? '');
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = IntCellValue(member.displayOrder);
        
        row++;
      }
    }
  }
  
  /// Create metadata sheet
  void _createMetadataSheet(Excel excel) {
    final sheet = excel['Metadata'];
    
    sheet.cell(CellIndex.indexByString('A1'))
      ..value = TextCellValue('Key')
      ..cellStyle = CellStyle(bold: true);
    sheet.cell(CellIndex.indexByString('B1'))
      ..value = TextCellValue('Value')
      ..cellStyle = CellStyle(bold: true);
    
    // Version
    sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue('Version');
    sheet.cell(CellIndex.indexByString('B2')).value = TextCellValue('1.0.0');
    
    // Export date
    sheet.cell(CellIndex.indexByString('A3')).value = TextCellValue('Export Date');
    sheet.cell(CellIndex.indexByString('B3')).value = TextCellValue(DateTime.now().toIso8601String());
    
    // Record counts
    sheet.cell(CellIndex.indexByString('A4')).value = TextCellValue('Total Masjid');
    sheet.cell(CellIndex.indexByString('B4')).value = IntCellValue(masjidService.masjidList.length);
    
    sheet.cell(CellIndex.indexByString('A5')).value = TextCellValue('Total Qariah');
    sheet.cell(CellIndex.indexByString('B5')).value = IntCellValue(qariahService.qariahList.length);
  }
  
  /// Validate Excel structure
  bool _validateExcelStructure(Excel excel) {
    final requiredSheets = ['Masjid', 'Qariah', 'AJK', 'Metadata'];
    
    for (final sheetName in requiredSheets) {
      if (!excel.tables.containsKey(sheetName)) {
        debugPrint('Missing sheet: $sheetName');
        return false;
      }
    }
    
    return true;
  }
  
  /// Read metadata from Excel
  Map<String, String> _readMetadata(Excel excel) {
    final metadata = <String, String>{};
    final sheet = excel['Metadata'];
    
    for (int row = 1; row < sheet.maxRows; row++) {
      final key = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value?.toString() ?? '';
      final value = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value?.toString() ?? '';
      
      if (key.isNotEmpty) {
        metadata[key] = value;
      }
    }
    
    return metadata;
  }
  
  /// Import Masjid data
  Future<void> _importMasjidData(Excel excel) async {
    final sheet = excel['Masjid'];
    
    for (int row = 1; row < sheet.maxRows; row++) {
      try {
        final id = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value?.toString() ?? '';
        if (id.isEmpty) continue;
        
        final masjid = Masjid(
          id: id,
          name: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value?.toString() ?? '',
          address: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value?.toString() ?? '',
          postcode: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value?.toString() ?? '',
          state: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value?.toString() ?? '',
          latitude: double.tryParse(sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value?.toString() ?? ''),
          longitude: double.tryParse(sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value?.toString() ?? ''),
          qariahCode: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value?.toString(),
          adminPassword: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: row)).value?.toString() ?? '123456',
          imageUrl: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: row)).value?.toString(),
          metadata: {},
        );
        
        // Check if exists
        final existing = masjidService.getMasjidById(id);
        if (existing == null) {
          await masjidService.addMasjid(masjid);
        }
        
      } catch (e) {
        debugPrint('Error importing masjid row $row: $e');
      }
    }
  }
  
  /// Import Qariah data
  Future<void> _importQariahData(Excel excel) async {
    final sheet = excel['Qariah'];
    
    for (int row = 1; row < sheet.maxRows; row++) {
      try {
        // Build CSV row from Excel data
        final csvParts = <String>[];
        for (int col = 0; col < 20; col++) { // Assume max 20 columns
          final value = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row)).value?.toString() ?? '';
          csvParts.add(value);
        }
        
        final csvRow = csvParts.join(',');
        if (csvRow.trim().isEmpty) continue;
        
        final qariah = Qariah.fromCsvRow(csvRow);
        
        // Check if exists
        final existing = qariahService.getQariahById(qariah.id);
        if (existing == null) {
          await qariahService.addQariah(qariah);
        }
        
      } catch (e) {
        debugPrint('Error importing qariah row $row: $e');
      }
    }
  }
  
  /// Import AJK data
  Future<void> _importAJKData(Excel excel) async {
    final sheet = excel['AJK'];
    
    for (int row = 1; row < sheet.maxRows; row++) {
      try {
        final masjidId = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value?.toString() ?? '';
        if (masjidId.isEmpty) continue;
        
        final member = AJKMember(
          id: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
          name: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value?.toString() ?? '',
          position: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value?.toString() ?? '',
          phoneNumber: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value?.toString() ?? '',
          imageUrl: sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value?.toString(),
          displayOrder: int.tryParse(sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value?.toString() ?? '0') ?? 0,
        );
        
        await masjidService.addAJKMember(masjidId, member);
        
      } catch (e) {
        debugPrint('Error importing AJK row $row: $e');
      }
    }
  }
}