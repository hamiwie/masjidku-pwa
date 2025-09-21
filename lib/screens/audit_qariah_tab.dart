import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services/qariah_service.dart';
import '../services/masjid_service.dart';

class AuditQariahTab extends StatefulWidget {
  final String? masjidId;
  
  const AuditQariahTab({
    Key? key,
    this.masjidId,
  }) : super(key: key);

  @override
  State<AuditQariahTab> createState() => _AuditQariahTabState();
}

class _AuditQariahTabState extends State<AuditQariahTab> {
  final QariahService _qariahService = QariahService.instance;
  final MasjidService _masjidService = MasjidService.instance;
  
  List<Qariah> _allQariah = [];
  List<Qariah> _filteredQariah = [];
  String _searchQuery = '';
  String _filterStatus = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    _allQariah = _qariahService.qariahList
        .where((q) => widget.masjidId == null || q.masjidId == widget.masjidId)
        .toList()
      ..sort((a, b) => b.registrationDate.compareTo(a.registrationDate));
    
    _applyFilters();
    
    setState(() => _isLoading = false);
  }

  void _applyFilters() {
    _filteredQariah = _allQariah.where((qariah) {
      // Status filter
      if (_filterStatus != 'all') {
        switch (_filterStatus) {
          case 'verified':
            if (qariah.verificationStatus != VerificationStatus.verified) return false;
            break;
          case 'pending':
            if (qariah.verificationStatus != VerificationStatus.pending) return false;
            break;
          case 'rejected':
            if (qariah.verificationStatus != VerificationStatus.rejected) return false;
            break;
          case 'duplicate':
            // Check for duplicate IC or phone
            final duplicates = _allQariah.where((q) => 
              q.id != qariah.id && 
              (q.icNumber == qariah.icNumber || q.phoneNumber == qariah.phoneNumber)
            ).toList();
            if (duplicates.isEmpty) return false;
            break;
        }
      }
      
      // Search filter
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        return qariah.name.toLowerCase().contains(query) ||
               (qariah.icNumber?.contains(query) ?? false) ||
               qariah.phoneNumber.contains(query) ||
               (qariah.address?.toLowerCase().contains(query) ?? false);
      }
      
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    return Column(
      children: [
        // Search and filter bar
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).colorScheme.surfaceVariant,
          child: Column(
            children: [
              TextField(
                decoration: InputDecoration(
                  labelText: 'Cari qariah',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            setState(() {
                              _searchQuery = '';
                              _applyFilters();
                            });
                          },
                        )
                      : null,
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                    _applyFilters();
                  });
                },
              ),
              const SizedBox(height: 16),
              
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('Semua', 'all'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Disahkan', 'verified'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Menunggu', 'pending'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Ditolak', 'rejected'),
                    const SizedBox(width: 8),
                    _buildFilterChip('Pendua', 'duplicate'),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Summary stats
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatCard(
                'Jumlah',
                _filteredQariah.length.toString(),
                Colors.blue,
              ),
              _buildStatCard(
                'Khairat',
                _filteredQariah.where((q) => q.isKhairatMember).length.toString(),
                Colors.green,
              ),
              _buildStatCard(
                'Warga Emas',
                _filteredQariah.where((q) => q.isWargaEmas).length.toString(),
                Colors.orange,
              ),
            ],
          ),
        ),
        
        // Data list
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _filteredQariah.length,
            itemBuilder: (context, index) {
              final qariah = _filteredQariah[index];
              final duplicates = _allQariah.where((q) => 
                q.id != qariah.id && 
                (q.icNumber == qariah.icNumber || q.phoneNumber == qariah.phoneNumber)
              ).toList();
              
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: duplicates.isNotEmpty ? Colors.red.shade50 : null,
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: _getStatusColor(qariah.verificationStatus),
                    child: Text(
                      qariah.name.isNotEmpty ? qariah.name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  title: Text(qariah.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('IC: ${qariah.icNumber ?? '-'} • ${qariah.phoneNumber}'),
                      if (duplicates.isNotEmpty)
                        Text(
                          'AMARAN: Pendua dijumpai!',
                          style: TextStyle(
                            color: Colors.red[700],
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDetailRow('Masjid', qariah.masjidId ?? '-'),
                          _buildDetailRow('Tarikh Daftar', 
                              DateFormat('dd/MM/yyyy HH:mm').format(qariah.registrationDate)),
                          _buildDetailRow('Status', qariah.verificationStatus.displayName),
                          if (qariah.verifiedAt != null)
                            _buildDetailRow('Tarikh Sahkan',
                                DateFormat('dd/MM/yyyy HH:mm').format(qariah.verifiedAt!)),
                          if (qariah.verifiedBy != null)
                            _buildDetailRow('Disahkan Oleh', qariah.verifiedBy!),
                          _buildDetailRow('Umur', '${qariah.age ?? '-'} tahun'),
                          _buildDetailRow('Jantina', qariah.gender ?? '-'),
                          _buildDetailRow('Alamat', qariah.address ?? '-'),
                          _buildDetailRow('Ahli Khairat', qariah.isKhairatMember ? 'Ya' : 'Tidak'),
                          if (qariah.qariahCode != null)
                            _buildDetailRow('Kod Qariah', qariah.qariahCode!),
                          if (qariah.familyHeadId != null)
                            _buildDetailRow('Ketua Keluarga ID', qariah.familyHeadId!),
                          if (qariah.familyMemberIds.isNotEmpty)
                            _buildDetailRow('Ahli Keluarga', '${qariah.familyMemberIds.length} orang'),
                          
                          // Show duplicates
                          if (duplicates.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Divider(),
                            Text(
                              'Pendua Dijumpai:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.red[700],
                              ),
                            ),
                            ...duplicates.map((dup) => Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dup.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text('IC: ${dup.icNumber ?? '-'}'),
                                    Text('Tel: ${dup.phoneNumber}'),
                                    Text('Masjid: ${dup.masjidId ?? '-'}'),
                                    Text('Tarikh: ${DateFormat('dd/MM/yyyy').format(dup.registrationDate)}'),
                                  ],
                                ),
                              ),
                            )),
                          ],
                          
                          const SizedBox(height: 16),
                          
                          // Action buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (qariah.verificationStatus == VerificationStatus.pending) ...[
                                TextButton.icon(
                                  onPressed: () => _updateStatus(qariah, VerificationStatus.rejected),
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  label: const Text('Tolak'),
                                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _updateStatus(qariah, VerificationStatus.verified),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Sahkan'),
                                ),
                              ],
                              if (qariah.verificationStatus == VerificationStatus.verified)
                                TextButton.icon(
                                  onPressed: () => _updateStatus(qariah, VerificationStatus.pending),
                                  icon: const Icon(Icons.undo),
                                  label: const Text('Batal Pengesahan'),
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

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterStatus == value;
    
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterStatus = selected ? value : 'all';
          _applyFilters();
        });
      },
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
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

  Color _getStatusColor(VerificationStatus status) {
    switch (status) {
      case VerificationStatus.verified:
        return Colors.green;
      case VerificationStatus.pending:
        return Colors.orange;
      case VerificationStatus.rejected:
        return Colors.red;
    }
  }

  Future<void> _updateStatus(Qariah qariah, VerificationStatus newStatus) async {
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
      verificationStatus: newStatus,
      verifiedAt: newStatus == VerificationStatus.verified ? DateTime.now() : null,
      verifiedBy: newStatus == VerificationStatus.verified ? 'developer' : null,
      isKhairatMember: qariah.isKhairatMember,
      khairatJoinDate: qariah.khairatJoinDate,
      khairatAmount: qariah.khairatAmount,
      qariahCode: qariah.qariahCode,
      metadata: qariah.metadata,
    );
    
    await _qariahService.updateQariah(qariah.id, updated);
    _loadData();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          newStatus == VerificationStatus.verified
              ? 'Qariah telah disahkan'
              : newStatus == VerificationStatus.rejected
                  ? 'Qariah telah ditolak'
                  : 'Status telah dikemaskini',
        ),
      ),
    );
  }
}