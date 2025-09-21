import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services/qariah_service.dart';

class PendaftaranMencurigakanTab extends StatefulWidget {
  final String? masjidId;
  
  const PendaftaranMencurigakanTab({
    Key? key,
    this.masjidId,
  }) : super(key: key);

  @override
  State<PendaftaranMencurigakanTab> createState() => _PendaftaranMencurigakanTabState();
}

class _PendaftaranMencurigakanTabState extends State<PendaftaranMencurigakanTab> {
  final QariahService _qariahService = QariahService.instance;
  
  List<SuspiciousRegistration> _suspiciousRegistrations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _analyzeSuspiciousRegistrations();
  }

  Future<void> _analyzeSuspiciousRegistrations() async {
    setState(() => _isLoading = true);
    
    final allQariah = _qariahService.qariahList
        .where((q) => widget.masjidId == null || q.masjidId == widget.masjidId)
        .toList();
    
    final suspiciousList = <SuspiciousRegistration>[];
    
    // Analyze for suspicious patterns
    for (final qariah in allQariah) {
      final reasons = <String>[];
      
      // 1. Check for duplicate IC
      final duplicateIC = allQariah
          .where((q) => q.id != qariah.id && q.icNumber == qariah.icNumber)
          .toList();
      if (duplicateIC.isNotEmpty) {
        reasons.add('IC pendua dengan ${duplicateIC.length} rekod lain');
      }
      
      // 2. Check for duplicate phone
      final duplicatePhone = allQariah
          .where((q) => q.id != qariah.id && q.phoneNumber == qariah.phoneNumber)
          .toList();
      if (duplicatePhone.isNotEmpty) {
        reasons.add('Telefon pendua dengan ${duplicatePhone.length} rekod lain');
      }
      
      // 3. Check for invalid IC format
      if (qariah.icNumber != null && !_qariahService.isValidMalaysianIC(qariah.icNumber!)) {
        reasons.add('Format IC tidak sah');
      }
      
      // 4. Check for mass registrations from same IP/device (simulated by time)
      final sameTimeRegistrations = allQariah
          .where((q) => 
              q.id != qariah.id &&
              q.registrationDate.difference(qariah.registrationDate).inMinutes.abs() < 5)
          .toList();
      if (sameTimeRegistrations.length > 3) {
        reasons.add('Pendaftaran beramai-ramai (${sameTimeRegistrations.length} dalam 5 minit)');
      }
      
      // 5. Check for suspicious age
      if (qariah.age != null) {
        if (qariah.age! > 120 || qariah.age! < 0) {
          reasons.add('Umur tidak munasabah (${qariah.age} tahun)');
        }
      }
      
      // 6. Check for incomplete data
      final missingFields = <String>[];
      if (qariah.icNumber == null || qariah.icNumber!.isEmpty) missingFields.add('IC');
      if (qariah.address == null || qariah.address!.isEmpty) missingFields.add('Alamat');
      if (qariah.gender == null || qariah.gender!.isEmpty) missingFields.add('Jantina');
      if (missingFields.length > 2) {
        reasons.add('Data tidak lengkap: ${missingFields.join(', ')}');
      }
      
      // 7. Check for rejected then re-registered
      if (qariah.verificationStatus == VerificationStatus.pending) {
        final previousRejected = allQariah
            .where((q) => 
                q.id != qariah.id &&
                q.icNumber == qariah.icNumber &&
                q.verificationStatus == VerificationStatus.rejected &&
                q.registrationDate.isBefore(qariah.registrationDate))
            .toList();
        if (previousRejected.isNotEmpty) {
          reasons.add('Daftar semula selepas ditolak');
        }
      }
      
      if (reasons.isNotEmpty) {
        suspiciousList.add(SuspiciousRegistration(
          qariah: qariah,
          reasons: reasons,
          relatedQariah: [...duplicateIC, ...duplicatePhone, ...sameTimeRegistrations]
              .toSet()
              .toList(),
        ));
      }
    }
    
    // Sort by number of reasons (most suspicious first)
    suspiciousList.sort((a, b) => b.reasons.length.compareTo(a.reasons.length));
    
    setState(() {
      _suspiciousRegistrations = suspiciousList;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (_suspiciousRegistrations.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.green),
            SizedBox(height: 16),
            Text(
              'Tiada pendaftaran mencurigakan dijumpai',
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      );
    }
    
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.red.shade50,
          child: Row(
            children: [
              Icon(Icons.warning, color: Colors.red.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_suspiciousRegistrations.length} pendaftaran mencurigakan dijumpai',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade700,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _exportReport,
                icon: const Icon(Icons.download),
                label: const Text('Eksport'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                ),
              ),
            ],
          ),
        ),
        
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _suspiciousRegistrations.length,
            itemBuilder: (context, index) {
              final suspicious = _suspiciousRegistrations[index];
              final qariah = suspicious.qariah;
              
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                color: Colors.red.shade50,
                child: ExpansionTile(
                  leading: Stack(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.red,
                        child: Text(
                          qariah.name.isNotEmpty ? qariah.name[0].toUpperCase() : '?',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            suspicious.reasons.length.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text(
                    qariah.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('IC: ${qariah.icNumber ?? '-'} • ${qariah.phoneNumber}'),
                      Text(
                        'Masjid: ${qariah.masjidId ?? '-'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Suspicious reasons
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Sebab Mencurigakan:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...suspicious.reasons.map((reason) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                                      Expanded(child: Text(reason)),
                                    ],
                                  ),
                                )),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Qariah details
                          _buildDetailRow('Tarikh Daftar', 
                              DateFormat('dd/MM/yyyy HH:mm').format(qariah.registrationDate)),
                          _buildDetailRow('Status', qariah.verificationStatus.displayName),
                          _buildDetailRow('Umur', '${qariah.age ?? '-'} tahun'),
                          _buildDetailRow('Alamat', qariah.address ?? '-'),
                          
                          // Related registrations
                          if (suspicious.relatedQariah.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Divider(),
                            const Text(
                              'Pendaftaran Berkaitan:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...suspicious.relatedQariah.map((related) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    related.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  Text('IC: ${related.icNumber ?? '-'}'),
                                  Text('Tel: ${related.phoneNumber}'),
                                  Text('Tarikh: ${DateFormat('dd/MM/yyyy').format(related.registrationDate)}'),
                                ],
                              ),
                            )),
                          ],
                          
                          const SizedBox(height: 16),
                          
                          // Actions
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => _investigateCase(suspicious),
                                icon: const Icon(Icons.search),
                                label: const Text('Siasat'),
                              ),
                              const SizedBox(width: 8),
                              if (qariah.verificationStatus == VerificationStatus.pending)
                                ElevatedButton.icon(
                                  onPressed: () => _blockRegistration(qariah),
                                  icon: const Icon(Icons.block),
                                  label: const Text('Sekat'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _investigateCase(SuspiciousRegistration suspicious) async {
    // TODO: Implement investigation workflow
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fungsi siasatan dalam pembangunan')),
    );
  }

  Future<void> _blockRegistration(Qariah qariah) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sekat Pendaftaran?'),
        content: Text(
          'Adakah anda pasti untuk menyekat pendaftaran ${qariah.name}?\n\n'
          'Tindakan ini akan menolak pendaftaran dan menyekat IC/telefon daripada mendaftar semula.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sekat'),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      // Update status to rejected
      final updated = Qariah(
        id: qariah.id,
        name: qariah.name,
        phoneNumber: qariah.phoneNumber,
        icNumber: qariah.icNumber,
        address: qariah.address,
        gender: qariah.gender,
        birthDate: qariah.birthDate,
        postcode: qariah.postcode,
        state: qariah.state,
        masjidId: qariah.masjidId,
        familyHeadId: qariah.familyHeadId,
        familyMemberIds: qariah.familyMemberIds,
        verificationStatus: VerificationStatus.rejected,
        verifiedAt: DateTime.now(),
        verifiedBy: 'developer-blocked',
        isKhairatMember: qariah.isKhairatMember,
        khairatJoinDate: qariah.khairatJoinDate,
        khairatAmount: qariah.khairatAmount,
        qariahCode: qariah.qariahCode,
        metadata: {
          ...qariah.metadata,
          'blocked': true,
          'blockedReason': 'Pendaftaran mencurigakan',
          'blockedAt': DateTime.now().toIso8601String(),
        },
      );
      
      await _qariahService.updateQariah(qariah.id, updated);
      
      // TODO: Add IC and phone to blocklist
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pendaftaran telah disekat'),
          backgroundColor: Colors.red,
        ),
      );
      
      _analyzeSuspiciousRegistrations();
    }
  }

  Future<void> _exportReport() async {
    // TODO: Generate PDF report
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fungsi eksport dalam pembangunan')),
    );
  }
}

class SuspiciousRegistration {
  final Qariah qariah;
  final List<String> reasons;
  final List<Qariah> relatedQariah;

  SuspiciousRegistration({
    required this.qariah,
    required this.reasons,
    required this.relatedQariah,
  });
}