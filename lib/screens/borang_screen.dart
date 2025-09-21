import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../models.dart';
import '../../services/whatsapp_service.dart';
import '../../services/qariah_service.dart';
import '../../services/masjid_service.dart';
import '../../services/khairat_service.dart';

// Move enum to top-level
enum FormType { registration, complaint, khairat }

/// Enhanced form management with family registration support and QR scanning
class BorangScreen extends StatefulWidget {
  final FormType? initialFormType;
  
  const BorangScreen({
    Key? key,
    this.initialFormType,
  }) : super(key: key);

  @override
  State<BorangScreen> createState() => _BorangScreenState();
}

class _BorangScreenState extends State<BorangScreen> {
  final WhatsAppService _whatsappService = WhatsAppService.instance;
  final QariahService _qariahService = QariahService.instance;
  final MasjidService _masjidService = MasjidService.instance;
  final KhairatService _khairatService = KhairatService.instance;
  
  // Form controllers with comprehensive validation
  final _formKey = GlobalKey<FormState>();
  FormType _selectedFormType = FormType.registration;
  Masjid? _currentMasjid;
  
  // Registration form controllers
  final _nameController = TextEditingController();
  final _icController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _qariahCodeController = TextEditingController();
  
  // Family members list
  final List<FamilyMemberData> _familyMembers = [];
  
  // Complaint form controllers
  final _complaintSubjectController = TextEditingController();
  final _complaintDetailsController = TextEditingController();
  final _complainantNameController = TextEditingController();
  final _complainantPhoneController = TextEditingController();
  
  // Additional form state
  String _selectedGender = 'Lelaki';
  String _selectedMaritalStatus = 'Bujang';
  DateTime? _selectedBirthDate;
  String _complaintCategory = 'Kemudahan';
  bool _isAnonymous = false;
  bool _isKhairatMember = false;
  double _khairatAmount = 50.0;
  
  // Loading state
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialFormType != null) {
      _selectedFormType = widget.initialFormType!;
    }
    _loadInitialData();
  }
  
  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    
    _currentMasjid = await _masjidService.getCurrentMasjid();
    
    if (_currentMasjid != null) {
      final khairatSettings = await _khairatService.getKhairatSettings(_currentMasjid!.id);
      _khairatAmount = khairatSettings['amount'] ?? 50.0;
    }
    
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Borang')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Borang'),
        elevation: 2,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Form type selector
              _buildFormTypeSelector(),
              const SizedBox(height: 24),
              
              // Dynamic form content
              Form(
                key: _formKey,
                child: _buildFormContent(),
              ),
              
              const SizedBox(height: 32),
              
              // Submit button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _submitForm,
                  icon: const Icon(Icons.send),
                  label: Text(_getSubmitButtonText()),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Info text
              Text(
                'Maklumat akan dihantar melalui WhatsApp ke pihak pengurusan masjid',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormTypeSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _FormTypeButton(
              icon: Icons.person_add,
              label: 'Pendaftaran\nAnak Qariah',
              isSelected: _selectedFormType == FormType.registration,
              onTap: () {
                setState(() {
                  _selectedFormType = FormType.registration;
                  _formKey.currentState?.reset();
                });
              },
            ),
          ),
          Container(
            width: 1,
            height: 60,
            color: Theme.of(context).dividerColor,
          ),
          Expanded(
            child: _FormTypeButton(
              icon: Icons.volunteer_activism,
              label: 'Khairat\nKematian',
              isSelected: _selectedFormType == FormType.khairat,
              onTap: () {
                setState(() {
                  _selectedFormType = FormType.khairat;
                  _formKey.currentState?.reset();
                });
              },
            ),
          ),
          Container(
            width: 1,
            height: 60,
            color: Theme.of(context).dividerColor,
          ),
          Expanded(
            child: _FormTypeButton(
              icon: Icons.report_problem,
              label: 'Aduan &\nMaklum Balas',
              isSelected: _selectedFormType == FormType.complaint,
              onTap: () {
                setState(() {
                  _selectedFormType = FormType.complaint;
                  _formKey.currentState?.reset();
                });
              },
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFormContent() {
    switch (_selectedFormType) {
      case FormType.registration:
        return _buildRegistrationForm();
      case FormType.khairat:
        return _buildKhairatForm();
      case FormType.complaint:
        return _buildComplaintForm();
    }
  }

  Widget _buildRegistrationForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Qariah Code with QR Scanner
        if (_currentMasjid?.qariahCode != null) ...[
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info, color: Colors.amber.shade700),
                      const SizedBox(width: 8),
                      Text(
                        'Kod Qariah Diperlukan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.amber.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _qariahCodeController,
                    decoration: InputDecoration(
                      labelText: 'Kod Qariah *',
                      hintText: 'Masukkan kod yang diberikan',
                      prefixIcon: const Icon(Icons.vpn_key),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: _scanQariahCode,
                        tooltip: 'Imbas kod QR',
                      ),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Sila masukkan kod qariah';
                      }
                      if (!_masjidService.validateQariahCode(_currentMasjid!, value)) {
                        return 'Kod qariah tidak sah';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        
        Text(
          'Maklumat Ketua Keluarga',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        
        // Full name
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Nama Penuh *',
            prefixIcon: Icon(Icons.person),
            hintText: 'Seperti dalam kad pengenalan',
          ),
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nama penuh';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        
        // IC Number with QR Scanner
        TextFormField(
          controller: _icController,
          decoration: InputDecoration(
            labelText: 'No. Kad Pengenalan *',
            prefixIcon: const Icon(Icons.credit_card),
            hintText: '123456-01-1234',
            suffixIcon: IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scanICNumber,
              tooltip: 'Imbas MyKad',
            ),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
            _IcNumberFormatter(),
          ],
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan no. kad pengenalan';
            }
            if (!_qariahService.isValidMalaysianIC(value)) {
              return 'No. kad pengenalan tidak sah';
            }
            
            // Check if IC already exists
            final existing = _qariahService.qariahList
                .where((q) => q.icNumber == value && q.masjidId == _currentMasjid?.id)
                .toList();
            
            if (existing.isNotEmpty) {
              return 'No. K/P telah didaftarkan oleh ${existing.first.name}';
            }
            
            return null;
          },
          onChanged: (value) {
            // Auto-detect gender from IC
            if (_qariahService.isValidMalaysianIC(value)) {
              final gender = _qariahService.getGenderFromIC(value);
              if (gender != null) {
                setState(() {
                  _selectedGender = gender;
                });
              }
              
              // Auto-detect birth date from IC
              final birthDate = _qariahService.getBirthDateFromIC(value);
              if (birthDate != null) {
                setState(() {
                  _selectedBirthDate = birthDate;
                });
              }
            }
          },
        ),
        const SizedBox(height: 16),
        
        // Birth date and Gender row
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: _selectBirthDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tarikh Lahir *',
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(
                    _selectedBirthDate == null
                        ? 'Pilih tarikh'
                        : '${_selectedBirthDate!.day}/${_selectedBirthDate!.month}/${_selectedBirthDate!.year}',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Jantina',
                  prefixIcon: Icon(Icons.wc),
                ),
                items: ['Lelaki', 'Perempuan'].map((gender) {
                  return DropdownMenuItem(
                    value: gender,
                    child: Text(gender),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedGender = value!);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        
        // Phone number
        TextFormField(
          controller: _phoneController,
          decoration: const InputDecoration(
            labelText: 'No. Telefon *',
            prefixIcon: Icon(Icons.phone),
            hintText: '0123456789',
          ),
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
            LengthLimitingTextInputFormatter(15),
          ],
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nombor telefon';
            }
            if (!_qariahService.isValidMalaysianPhone(value)) {
              return 'Nombor telefon tidak sah';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        
        // Marital status
        DropdownButtonFormField<String>(
          value: _selectedMaritalStatus,
          decoration: const InputDecoration(
            labelText: 'Status Perkahwinan',
            prefixIcon: Icon(Icons.family_restroom),
          ),
          items: ['Bujang', 'Berkahwin', 'Duda', 'Janda'].map((status) {
            return DropdownMenuItem(
              value: status,
              child: Text(status),
            );
          }).toList(),
          onChanged: (value) {
            setState(() => _selectedMaritalStatus = value!);
          },
        ),
        const SizedBox(height: 16),
        
        // Address
        TextFormField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Alamat Rumah *',
            prefixIcon: Icon(Icons.home),
            alignLabelWithHint: true,
          ),
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan alamat';
            }
            return null;
          },
        ),
        const SizedBox(height: 24),
        
        // Family Members Section
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Ahli Keluarga',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addFamilyMember,
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                
                if (_familyMembers.isEmpty)
                  Text(
                    'Tiada ahli keluarga ditambah',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    ),
                  )
                else
                  ..._familyMembers.map((member) => _buildFamilyMemberCard(member)).toList(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        
        // Emergency Contact
        Text(
          'Maklumat Kecemasan',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        
        // Emergency contact name
        TextFormField(
          controller: _emergencyContactController,
          decoration: const InputDecoration(
            labelText: 'Nama Waris/Kenalan Terdekat *',
            prefixIcon: Icon(Icons.contact_emergency),
          ),
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nama waris';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        
        // Emergency contact phone
        TextFormField(
          controller: _emergencyPhoneController,
          decoration: const InputDecoration(
            labelText: 'No. Telefon Waris *',
            prefixIcon: Icon(Icons.phone_in_talk),
            hintText: '0123456789',
          ),
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
            LengthLimitingTextInputFormatter(15),
          ],
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nombor telefon waris';
            }
            if (!_qariahService.isValidMalaysianPhone(value)) {
              return 'Nombor telefon tidak sah';
            }
            return null;
          },
        ),
        const SizedBox(height: 24),
        
        // Khairat Option
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.volunteer_activism, color: Colors.green.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Khairat Kematian',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('Saya ingin menyertai Khairat Kematian'),
                  subtitle: Text(
                    'Yuran tahunan: RM${_khairatAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  value: _isKhairatMember,
                  onChanged: (value) {
                    setState(() => _isKhairatMember = value);
                  },
                ),
                if (_isKhairatMember) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Pautan pembayaran akan dihantar selepas pendaftaran disahkan',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildKhairatForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          color: Colors.green.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info, color: Colors.green.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Khairat Kematian',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Yuran tahunan: RM${_khairatAmount.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manfaat: Bantuan pengurusan jenazah untuk ahli keluarga',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.green.shade700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        
        Text(
          'Maklumat Pemohon',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        
        // Check if user is already registered
        TextFormField(
          controller: _icController,
          decoration: InputDecoration(
            labelText: 'No. Kad Pengenalan *',
            prefixIcon: const Icon(Icons.credit_card),
            hintText: '123456-01-1234',
            suffixIcon: IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scanICNumber,
              tooltip: 'Imbas MyKad',
            ),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
            _IcNumberFormatter(),
          ],
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan no. kad pengenalan';
            }
            if (!_qariahService.isValidMalaysianIC(value)) {
              return 'No. kad pengenalan tidak sah';
            }
            return null;
          },
          onChanged: (value) {
            if (_qariahService.isValidMalaysianIC(value)) {
              // Check if already registered
              final existing = _qariahService.qariahList
                  .where((q) => 
                      q.icNumber == value && 
                      q.masjidId == _currentMasjid?.id &&
                      q.verificationStatus == VerificationStatus.verified)
                  .toList();
              
              if (existing.isNotEmpty) {
                final qariah = existing.first;
                _nameController.text = qariah.name;
                _phoneController.text = qariah.phoneNumber;
                
                if (qariah.isKhairatMember) {
                  _showSnackBar('Anda sudah menjadi ahli khairat', isError: true);
                }
              }
            }
          },
        ),
        const SizedBox(height: 16),
        
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Nama Penuh *',
            prefixIcon: Icon(Icons.person),
          ),
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nama penuh';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        
        TextFormField(
          controller: _phoneController,
          decoration: const InputDecoration(
            labelText: 'No. Telefon *',
            prefixIcon: Icon(Icons.phone),
            hintText: '0123456789',
          ),
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
            LengthLimitingTextInputFormatter(15),
          ],
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan nombor telefon';
            }
            if (!_qariahService.isValidMalaysianPhone(value)) {
              return 'Nombor telefon tidak sah';
            }
            return null;
          },
        ),
        const SizedBox(height: 24),
        
        // Payment info
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Maklumat Pembayaran',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                ListTile(
                  leading: const Icon(Icons.account_balance),
                  title: const Text('Akaun Bank Masjid'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bank: ${_currentMasjid?.metadata['bankName'] ?? 'Maybank'}'),
                      Text('No. Akaun: ${_currentMasjid?.metadata['accountNumber'] ?? '1234567890'}'),
                      Text('Nama: ${_currentMasjid?.name ?? 'Masjid'}'),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                
                Text(
                  'Sila buat pembayaran dan simpan resit untuk pengesahan',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComplaintForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Maklumat Aduan',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        
        // Complaint category
        DropdownButtonFormField<String>(
          value: _complaintCategory,
          decoration: const InputDecoration(
            labelText: 'Kategori Aduan',
            prefixIcon: Icon(Icons.category),
          ),
          items: [
            'Kemudahan',
            'Kebersihan',
            'Keselamatan',
            'Aktiviti',
            'Pengurusan',
            'Lain-lain',
          ].map((category) {
            return DropdownMenuItem(
              value: category,
              child: Text(category),
            );
          }).toList(),
          onChanged: (value) {
            setState(() => _complaintCategory = value!);
          },
        ),
        const SizedBox(height: 16),
        
        // Subject
        TextFormField(
          controller: _complaintSubjectController,
          decoration: const InputDecoration(
            labelText: 'Tajuk Aduan *',
            prefixIcon: Icon(Icons.title),
          ),
          textCapitalization: TextCapitalization.sentences,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Sila masukkan tajuk aduan';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        
        // Details
       TextFormField(
         controller: _complaintDetailsController,
         decoration: const InputDecoration(
           labelText: 'Butiran Aduan *',
           prefixIcon: Icon(Icons.description),
           alignLabelWithHint: true,
           hintText: 'Sila terangkan dengan terperinci',
         ),
         maxLines: 5,
         textCapitalization: TextCapitalization.sentences,
         validator: (value) {
           if (value == null || value.trim().isEmpty) {
             return 'Sila masukkan butiran aduan';
           }
           if (value.trim().length < 20) {
             return 'Butiran aduan terlalu ringkas';
           }
           return null;
         },
       ),
       const SizedBox(height: 24),
       
       // Anonymous toggle
       SwitchListTile(
         title: const Text('Hantar sebagai tanpa nama'),
         subtitle: const Text(
           'Identiti anda akan dirahsiakan',
           style: TextStyle(fontSize: 12),
         ),
         value: _isAnonymous,
         onChanged: (value) {
           setState(() => _isAnonymous = value);
         },
       ),
       
       if (!_isAnonymous) ...[
         const SizedBox(height: 16),
         Text(
           'Maklumat Pengadu',
           style: Theme.of(context).textTheme.titleMedium?.copyWith(
             fontWeight: FontWeight.bold,
           ),
         ),
         const SizedBox(height: 16),
         
         // Complainant name
         TextFormField(
           controller: _complainantNameController,
           decoration: const InputDecoration(
             labelText: 'Nama *',
             prefixIcon: Icon(Icons.person),
           ),
           textCapitalization: TextCapitalization.words,
           validator: (value) {
             if (!_isAnonymous && 
                 (value == null || value.trim().isEmpty)) {
               return 'Sila masukkan nama';
             }
             return null;
           },
         ),
         const SizedBox(height: 16),
         
         // Complainant phone
         TextFormField(
           controller: _complainantPhoneController,
           decoration: const InputDecoration(
             labelText: 'No. Telefon *',
             prefixIcon: Icon(Icons.phone),
             hintText: '0123456789',
           ),
           keyboardType: TextInputType.phone,
           inputFormatters: [
             FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
             LengthLimitingTextInputFormatter(15),
           ],
           validator: (value) {
             if (!_isAnonymous && 
                 (value == null || value.trim().isEmpty)) {
               return 'Sila masukkan nombor telefon';
             }
             if (!_isAnonymous && 
                 value != null && 
                 !_qariahService.isValidMalaysianPhone(value)) {
               return 'Nombor telefon tidak sah';
             }
             return null;
           },
         ),
       ],
     ],
   );
 }
 
 Widget _buildFamilyMemberCard(FamilyMemberData member) {
   return Card(
     margin: const EdgeInsets.only(bottom: 8),
     child: ListTile(
       leading: CircleAvatar(
         child: Text(member.name[0].toUpperCase()),
       ),
       title: Text(member.name),
       subtitle: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           Text('${member.relationship} • ${member.gender}'),
           if (member.icNumber != null)
             Text('K/P: ${_qariahService.formatMalaysianIC(member.icNumber!)}'),
           if (member.phoneNumber != null)
             Text('Tel: ${member.phoneNumber}'),
         ],
       ),
       trailing: IconButton(
         icon: const Icon(Icons.delete),
         onPressed: () {
           setState(() {
             _familyMembers.remove(member);
           });
         },
       ),
     ),
   );
 }
 
 Future<void> _addFamilyMember() async {
   final nameController = TextEditingController();
   final icController = TextEditingController();
   final phoneController = TextEditingController();
   final relationshipController = TextEditingController();
   String gender = 'Lelaki';
   DateTime? birthDate;
   
   final result = await showDialog<FamilyMemberData>(
     context: context,
     barrierDismissible: false,
     builder: (context) => StatefulBuilder(
       builder: (context, setDialogState) => AlertDialog(
         title: const Text('Tambah Ahli Keluarga'),
         content: SingleChildScrollView(
           child: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               TextField(
                 controller: nameController,
                 decoration: const InputDecoration(
                   labelText: 'Nama *',
                   prefixIcon: Icon(Icons.person),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: icController,
                 decoration: InputDecoration(
                   labelText: 'No. K/P (Jika ada)',
                   prefixIcon: const Icon(Icons.credit_card),
                   hintText: '123456-01-1234',
                   suffixIcon: IconButton(
                     icon: const Icon(Icons.qr_code_scanner),
                     onPressed: () async {
                       // Scan IC for family member
                       final scannedIC = await _scanQRCode();
                       if (scannedIC != null) {
                         icController.text = scannedIC;
                         
                         // Auto-detect gender and birth date
                         if (_qariahService.isValidMalaysianIC(scannedIC)) {
                           final detectedGender = _qariahService.getGenderFromIC(scannedIC);
                           final detectedBirthDate = _qariahService.getBirthDateFromIC(scannedIC);
                           
                           if (detectedGender != null) {
                             setDialogState(() {
                               gender = detectedGender;
                             });
                           }
                           if (detectedBirthDate != null) {
                             birthDate = detectedBirthDate;
                           }
                         }
                       }
                     },
                   ),
                 ),
                 keyboardType: TextInputType.number,
                 inputFormatters: [
                   FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
                   _IcNumberFormatter(),
                 ],
                 onChanged: (value) {
                   if (_qariahService.isValidMalaysianIC(value)) {
                     final detectedGender = _qariahService.getGenderFromIC(value);
                     final detectedBirthDate = _qariahService.getBirthDateFromIC(value);
                     
                     if (detectedGender != null) {
                       setDialogState(() {
                         gender = detectedGender;
                       });
                     }
                     if (detectedBirthDate != null) {
                       birthDate = detectedBirthDate;
                     }
                   }
                 },
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: phoneController,
                 decoration: const InputDecoration(
                   labelText: 'No. Telefon (Jika ada)',
                   prefixIcon: Icon(Icons.phone),
                   hintText: '0123456789',
                 ),
                 keyboardType: TextInputType.phone,
                 inputFormatters: [
                   FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
                   LengthLimitingTextInputFormatter(15),
                 ],
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: relationshipController,
                 decoration: const InputDecoration(
                   labelText: 'Hubungan *',
                   prefixIcon: Icon(Icons.family_restroom),
                   hintText: 'Cth: Anak, Isteri, Ibu',
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               DropdownButtonFormField<String>(
                 value: gender,
                 decoration: const InputDecoration(
                   labelText: 'Jantina',
                   prefixIcon: Icon(Icons.wc),
                 ),
                 items: ['Lelaki', 'Perempuan'].map((g) {
                   return DropdownMenuItem(
                     value: g,
                     child: Text(g),
                   );
                 }).toList(),
                 onChanged: (value) {
                   setDialogState(() {
                     gender = value!;
                   });
                 },
               ),
             ],
           ),
         ),
         actions: [
           TextButton(
             onPressed: () => Navigator.pop(context),
             child: const Text('Batal'),
           ),
           ElevatedButton(
             onPressed: () {
               if (nameController.text.isEmpty || 
                   relationshipController.text.isEmpty) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(
                     content: Text('Sila isi maklumat wajib'),
                     backgroundColor: Colors.red,
                   ),
                 );
                 return;
               }
               
               Navigator.pop(
                 context,
                 FamilyMemberData(
                   name: nameController.text.trim(),
                   icNumber: icController.text.trim().isEmpty 
                       ? null 
                       : icController.text.trim(),
                   phoneNumber: phoneController.text.trim().isEmpty
                       ? null
                       : phoneController.text.trim(),
                   relationship: relationshipController.text.trim(),
                   gender: gender,
                   birthDate: birthDate,
                 ),
               );
             },
             child: const Text('Tambah'),
           ),
         ],
       ),
     ),
   );
   
   if (result != null) {
     setState(() {
       _familyMembers.add(result);
     });
   }
 }
 
 // QR Scanner Implementation
 Future<void> _scanQariahCode() async {
   final scannedCode = await _scanQRCode();
   if (scannedCode != null) {
     setState(() {
       _qariahCodeController.text = scannedCode;
     });
   }
 }
 
 Future<void> _scanICNumber() async {
   final scannedIC = await _scanQRCode();
   if (scannedIC != null) {
     // Extract IC number from scanned data (MyKad format)
     final icRegex = RegExp(r'\d{6}-?\d{2}-?\d{4}');
     final match = icRegex.firstMatch(scannedIC);
     
     if (match != null) {
       final icNumber = match.group(0)!;
       setState(() {
         _icController.text = icNumber;
       });
       
       // Auto-detect gender and birth date
       if (_qariahService.isValidMalaysianIC(icNumber)) {
         final gender = _qariahService.getGenderFromIC(icNumber);
         final birthDate = _qariahService.getBirthDateFromIC(icNumber);
         
         if (gender != null) {
           setState(() {
             _selectedGender = gender;
           });
         }
         
         if (birthDate != null) {
           setState(() {
             _selectedBirthDate = birthDate;
           });
         }
       }
     } else {
       _showSnackBar('Gagal membaca no. K/P dari kod QR', isError: true);
     }
   }
 }
 
 Future<String?> _scanQRCode() async {
   try {
     final result = await Navigator.push<String>(
       context,
       MaterialPageRoute(
         builder: (context) => const QRScannerView(),
       ),
     );
     
     return result;
   } catch (e) {
     print('QR scanning error: $e');
     _showSnackBar('Ralat semasa mengimbas kod QR', isError: true);
     return null;
   }
 }
 
 String _getSubmitButtonText() {
   switch (_selectedFormType) {
     case FormType.registration:
       return 'Hantar Pendaftaran';
     case FormType.khairat:
       return 'Mohon Khairat';
     case FormType.complaint:
       return 'Hantar Aduan';
   }
 }

 /// Select birth date
 Future<void> _selectBirthDate() async {
   final date = await showDatePicker(
     context: context,
     initialDate: _selectedBirthDate ?? 
         DateTime.now().subtract(const Duration(days: 365 * 20)),
     firstDate: DateTime(1900),
     lastDate: DateTime.now(),
   );
   
   if (date != null) {
     setState(() => _selectedBirthDate = date);
   }
 }

 /// Submit form with WhatsApp integration
 Future<void> _submitForm() async {
   if (_formKey.currentState!.validate()) {
     // Additional validation
     if (_selectedFormType == FormType.registration) {
       if (_selectedBirthDate == null) {
         _showSnackBar('Sila pilih tarikh lahir', isError: true);
         return;
       }
       
       if (_currentMasjid?.qariahCode != null && 
           !_masjidService.validateQariahCode(_currentMasjid!, _qariahCodeController.text)) {
         _showSnackBar('Kod qariah tidak sah', isError: true);
         return;
       }
     }
     
     // Process based on form type
     switch (_selectedFormType) {
       case FormType.registration:
         await _submitRegistration();
         break;
       case FormType.khairat:
         await _submitKhairat();
         break;
       case FormType.complaint:
         await _submitComplaint();
         break;
     }
   }
 }
 
 Future<void> _submitRegistration() async {
   // Create family registration
   final familyHeadQariah = Qariah(
     name: _nameController.text.trim(),
     phoneNumber: _phoneController.text.trim(),
     icNumber: _icController.text.trim(),
     address: _addressController.text.trim(),
     gender: _selectedGender,
     birthDate: _selectedBirthDate,
     masjidId: _currentMasjid?.id,
     isKhairatMember: _isKhairatMember,
     khairatJoinDate: _isKhairatMember ? DateTime.now() : null,
     khairatAmount: _isKhairatMember ? _khairatAmount : null,
     qariahCode: _qariahCodeController.text.trim().isEmpty 
         ? null 
         : _qariahCodeController.text.trim(),
     verificationStatus: VerificationStatus.pending,
     metadata: {
       'emergencyContact': _emergencyContactController.text.trim(),
       'emergencyPhone': _emergencyPhoneController.text.trim(),
       'maritalStatus': _selectedMaritalStatus,
       'registeredViaForm': true,
     },
   );
   
   // Add family head
   final headSuccess = await _qariahService.addQariah(familyHeadQariah);
   
   if (!headSuccess) {
     _showSnackBar('Pendaftaran gagal. Mungkin data sudah wujud.', isError: true);
     return;
   }
   
   // Add family members
   final memberIds = <String>[];
   final familyPhoneNumbers = <String>[];
   
   for (final member in _familyMembers) {
     final memberQariah = Qariah(
       name: member.name,
       phoneNumber: member.phoneNumber ?? _phoneController.text.trim(), // Use family head's phone if not provided
       icNumber: member.icNumber,
       address: _addressController.text.trim(),
       gender: member.gender,
       birthDate: member.birthDate,
       masjidId: _currentMasjid?.id,
       familyHeadId: familyHeadQariah.id,
       verificationStatus: VerificationStatus.pending,
       metadata: {
         'relationship': member.relationship,
         'registeredViaForm': true,
       },
     );
     
     final memberAdded = await _qariahService.addQariah(memberQariah);
     if (memberAdded) {
       memberIds.add(memberQariah.id);
       if (member.phoneNumber != null && member.phoneNumber!.isNotEmpty) {
         familyPhoneNumbers.add(member.phoneNumber!);
       }
     }
   }
   
   // Update family head with member IDs
   if (memberIds.isNotEmpty) {
     await _qariahService.updateQariah(
       familyHeadQariah.id,
       Qariah(
         id: familyHeadQariah.id,
         name: familyHeadQariah.name,
         phoneNumber: familyHeadQariah.phoneNumber,
         icNumber: familyHeadQariah.icNumber,
         address: familyHeadQariah.address,
         gender: familyHeadQariah.gender,
         birthDate: familyHeadQariah.birthDate,
         masjidId: familyHeadQariah.masjidId,
         familyMemberIds: memberIds,
         isKhairatMember: familyHeadQariah.isKhairatMember,
         khairatJoinDate: familyHeadQariah.khairatJoinDate,
         khairatAmount: familyHeadQariah.khairatAmount,
         qariahCode: familyHeadQariah.qariahCode,
         verificationStatus: familyHeadQariah.verificationStatus,
         metadata: familyHeadQariah.metadata,
       ),
     );
   }
   
   // Generate message
   final message = _generateRegistrationMessage(familyHeadQariah);
   
   // Send via WhatsApp to admin
   final success = await _whatsappService.broadcastMessage(message);
   
   // Send notification to family members with app link
   final appLink = 'https://play.google.com/store/apps/details?id=com.masjidku.app';
   final familyMessage = '''
Assalamualaikum,

Anda telah didaftarkan sebagai ahli keluarga di ${_currentMasjid?.name ?? 'Masjid'}.

Ketua Keluarga: ${familyHeadQariah.name}

Sila muat turun aplikasi MasjidKu untuk kemaskini maklumat peribadi anda:
$appLink

Terima kasih.
''';

   // Send to all family members with phone numbers
   for (final phoneNumber in familyPhoneNumbers) {
     await _whatsappService.sendMessage(
       phoneNumber: phoneNumber,
       message: familyMessage,
     );
   }
   
   if (success || familyPhoneNumbers.isNotEmpty) {
     // Navigate back to home screen
     if (mounted) {
       Navigator.of(context).popUntil((route) => route.isFirst);
       _showSnackBar('Pendaftaran telah dihantar untuk pengesahan');
     }
   } else {
     // Fallback to share
     await _whatsappService.shareText(message);
   }
 }
 
 Future<void> _submitKhairat() async {
   // Check if already registered
   final existingList = _qariahService.qariahList
       .where((q) => 
           q.icNumber == _icController.text.trim() && 
           q.masjidId == _currentMasjid?.id)
       .toList();
   
   if (existingList.isEmpty) {
     _showSnackBar('Sila daftar sebagai anak qariah terlebih dahulu', isError: true);
     return;
   }
   
   final existing = existingList.first;
   
   if (existing.isKhairatMember) {
     _showSnackBar('Anda sudah menjadi ahli khairat', isError: true);
     return;
   }
   
   // Update to khairat member
   final updated = Qariah(
     id: existing.id,
     name: existing.name,
     phoneNumber: existing.phoneNumber,
     icNumber: existing.icNumber,
     address: existing.address,
     gender: existing.gender,
     birthDate: existing.birthDate,
     masjidId: existing.masjidId,
     familyHeadId: existing.familyHeadId,
     familyMemberIds: existing.familyMemberIds,
     verificationStatus: existing.verificationStatus,
     verifiedAt: existing.verifiedAt,
     verifiedBy: existing.verifiedBy,
     isKhairatMember: true,
     khairatJoinDate: DateTime.now(),
     khairatAmount: _khairatAmount,
     qariahCode: existing.qariahCode,
     metadata: {
       ...existing.metadata,
       'khairatRequestedViaForm': true,
     },
   );
   
   await _qariahService.updateQariah(existing.id, updated);
   
   // Generate message
   final message = _generateKhairatMessage();
   
   // Send via WhatsApp
   final success = await _whatsappService.broadcastMessage(message);
   
   if (success) {
     if (mounted) {
       Navigator.of(context).popUntil((route) => route.isFirst);
       _showSnackBar('Permohonan khairat telah dihantar');
     }
   } else {
     // Fallback to share
     await _whatsappService.shareText(message);
   }
 }
 
 Future<void> _submitComplaint() async {
   // Generate message
   final message = _generateComplaintMessage();
   
   // Send via WhatsApp
   final success = await _whatsappService.broadcastMessage(message);
   
   if (success) {
     if (mounted) {
       Navigator.of(context).popUntil((route) => route.isFirst);
       _showSnackBar('Aduan telah dihantar');
     }
   } else {
     // Fallback to share
     await _whatsappService.shareText(message);
   }
 }

 /// Generate registration message
 String _generateRegistrationMessage(Qariah qariah) {
   final data = <String, String>{
     'Jenis': 'PENDAFTARAN ANAK QARIAH',
     'Masjid': _currentMasjid?.name ?? 'Masjid',
     'Nama Penuh': qariah.name,
     'No. K/P': qariah.icNumber ?? '-',
     'Tarikh Lahir': qariah.birthDate != null
         ? '${qariah.birthDate!.day}/${qariah.birthDate!.month}/${qariah.birthDate!.year}'
         : '-',
     'Jantina': qariah.gender ?? '-',
     'No. Telefon': qariah.phoneNumber,
     'Status Perkahwinan': _selectedMaritalStatus,
     'Alamat': qariah.address ?? '-',
     'Nama Waris': _emergencyContactController.text.trim(),
     'No. Tel Waris': _emergencyPhoneController.text.trim(),
   };
   
   if (_familyMembers.isNotEmpty) {
     data['Ahli Keluarga'] = _familyMembers
         .map((m) => '${m.name} (${m.relationship})')
         .join(', ');
   }
   
   if (qariah.isKhairatMember) {
     data['Khairat'] = 'Ya (RM${qariah.khairatAmount?.toStringAsFixed(2) ?? '0.00'})';
   }
   
   if (qariah.qariahCode != null) {
     data['Kod Qariah'] = qariah.qariahCode!;
   }
   
   return _whatsappService.generateRegistrationMessage(data);
 }
 
 /// Generate khairat message
 String _generateKhairatMessage() {
   final data = <String, String>{
     'Jenis': 'PERMOHONAN KHAIRAT KEMATIAN',
     'Masjid': _currentMasjid?.name ?? 'Masjid',
     'Nama': _nameController.text.trim(),
     'No. K/P': _icController.text.trim(),
     'No. Telefon': _phoneController.text.trim(),
     'Yuran Tahunan': 'RM${_khairatAmount.toStringAsFixed(2)}',
     'Tarikh': '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
   };
   
   return _whatsappService.generateRegistrationMessage(data);
 }

 /// Generate complaint message
 String _generateComplaintMessage() {
   final data = <String, String>{
     'Kategori': _complaintCategory,
     'Tajuk': _complaintSubjectController.text.trim(),
     'Butiran': _complaintDetailsController.text.trim(),
   };
   
   if (!_isAnonymous) {
     data['Nama Pengadu'] = _complainantNameController.text.trim();
     data['No. Telefon'] = _complainantPhoneController.text.trim();
   } else {
     data['Status'] = 'Aduan Tanpa Nama';
   }
   
   data['Tarikh'] = '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}';
   data['Masjid'] = _currentMasjid?.name ?? 'Masjid';
   
   return _whatsappService.generateComplaintMessage(data);
 }

 /// Clear form
 void _clearForm() {
   _formKey.currentState?.reset();
   
   // Clear all controllers
   _nameController.clear();
   _icController.clear();
   _phoneController.clear();
   _addressController.clear();
   _emergencyContactController.clear();
   _emergencyPhoneController.clear();
   _qariahCodeController.clear();
   _complaintSubjectController.clear();
   _complaintDetailsController.clear();
   _complainantNameController.clear();
   _complainantPhoneController.clear();
   
   // Reset state
   setState(() {
     _selectedBirthDate = null;
     _selectedGender = 'Lelaki';
     _selectedMaritalStatus = 'Bujang';
     _complaintCategory = 'Kemudahan';
     _isAnonymous = false;
     _isKhairatMember = false;
     _familyMembers.clear();
   });
 }

 void _showSnackBar(String message, {bool isError = false}) {
   ScaffoldMessenger.of(context).showSnackBar(
     SnackBar(
       content: Text(message),
       backgroundColor: isError ? Colors.red : null,
     ),
   );
 }

 @override
 void dispose() {
   _nameController.dispose();
   _icController.dispose();
   _phoneController.dispose();
   _addressController.dispose();
   _emergencyContactController.dispose();
   _emergencyPhoneController.dispose();
   _qariahCodeController.dispose();
   _complaintSubjectController.dispose();
   _complaintDetailsController.dispose();
   _complainantNameController.dispose();
   _complainantPhoneController.dispose();
   super.dispose();
 }
}

/// Form type button widget
class _FormTypeButton extends StatelessWidget {
 final IconData icon;
 final String label;
 final bool isSelected;
 final VoidCallback onTap;

 const _FormTypeButton({
   Key? key,
   required this.icon,
   required this.label,
   required this.isSelected,
   required this.onTap,
 }) : super(key: key);

 @override
 Widget build(BuildContext context) {
   return InkWell(
     onTap: onTap,
     borderRadius: BorderRadius.circular(12),
     child: Container(
       padding: const EdgeInsets.symmetric(vertical: 16),
       decoration: BoxDecoration(
         color: isSelected
             ? Theme.of(context).colorScheme.primaryContainer
             : Colors.transparent,
         borderRadius: BorderRadius.circular(12),
       ),
       child: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           Icon(
             icon,
             size: 32,
             color: isSelected
                 ? Theme.of(context).colorScheme.primary
                 : Theme.of(context).colorScheme.onSurfaceVariant,
           ),
           const SizedBox(height: 8),
           Text(
             label,
             textAlign: TextAlign.center,
             style: TextStyle(
               fontSize: 12,
               fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
               color: isSelected
                   ? Theme.of(context).colorScheme.primary
                   : Theme.of(context).colorScheme.onSurfaceVariant,
             ),
           ),
         ],
       ),
     ),
   );
 }
}

/// IC number formatter
class _IcNumberFormatter extends TextInputFormatter {
 @override
 TextEditingValue formatEditUpdate(
   TextEditingValue oldValue,
   TextEditingValue newValue,
 ) {
   final text = newValue.text.replaceAll('-', '');
   final buffer = StringBuffer();
   
   for (int i = 0; i < text.length && i < 12; i++) {
     if (i == 6 || i == 8) {
       buffer.write('-');
     }
     buffer.write(text[i]);
   }
   
   final string = buffer.toString();
   return newValue.copyWith(
     text: string,
     selection: TextSelection.collapsed(offset: string.length),
   );
 }
}

/// Family member data class
class FamilyMemberData {
 final String name;
 final String? icNumber;
 final String relationship;
 final String gender;
 final DateTime? birthDate;
 final String? phoneNumber;

 FamilyMemberData({
   required this.name,
   this.icNumber,
   required this.relationship,
   required this.gender,
   this.birthDate,
   this.phoneNumber,
 });
}

/// QR Scanner View Implementation
class QRScannerView extends StatefulWidget {
 const QRScannerView({Key? key}) : super(key: key);

 @override
 State<QRScannerView> createState() => _QRScannerViewState();
}

class _QRScannerViewState extends State<QRScannerView> {
 MobileScannerController cameraController = MobileScannerController();
 bool _screenOpened = false;

 @override
 Widget build(BuildContext context) {
   return Scaffold(
     backgroundColor: Colors.black,
     appBar: AppBar(
       backgroundColor: Colors.transparent,
       title: const Text(
         'Imbas Kod QR',
         style: TextStyle(color: Colors.white),
       ),
       iconTheme: const IconThemeData(color: Colors.white),
       actions: [
         IconButton(
           onPressed: () => cameraController.toggleTorch(),
           icon: ValueListenableBuilder(
             valueListenable: cameraController.torchState,
             builder: (context, state, child) {
               switch (state) {
                 case TorchState.off:
                   return const Icon(Icons.flash_off, color: Colors.grey);
                 case TorchState.on:
                   return const Icon(Icons.flash_on, color: Colors.yellow);
              }
            },
          ),
        ),
        IconButton(
          onPressed: () => cameraController.switchCamera(),
          icon: ValueListenableBuilder(
            valueListenable: cameraController.cameraFacingState,
            builder: (context, state, child) {
              switch (state) {
                case CameraFacing.front:
                  return const Icon(Icons.camera_front);
                case CameraFacing.back:
                  return const Icon(Icons.camera_rear);
              }
            },
          ),
        ),
      ],
    ),
    body: Stack(
      children: [
        MobileScanner(
          controller: cameraController,
          onDetect: (capture) {
            final List<Barcode> barcodes = capture.barcodes;
            for (final barcode in barcodes) {
              final String? code = barcode.rawValue;
              if (code != null && !_screenOpened) {
                _foundBarcode(code);
              }
            }
          },
        ),
        // Overlay with scanning area
        Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.5),
          ),
          child: Stack(
            children: [
              Center(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.white,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              // Scanning animation
              Center(
                child: Container(
                  width: 300,
                  height: 300,
                  child: Stack(
                    children: [
                      // Corner markers
                      Positioned(
                        top: 0,
                        left: 0,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: Colors.green, width: 4),
                              left: BorderSide(color: Colors.green, width: 4),
                            ),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: Colors.green, width: 4),
                              right: BorderSide(color: Colors.green, width: 4),
                            ),
                            borderRadius: BorderRadius.only(
                              topRight: Radius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Colors.green, width: 4),
                              left: BorderSide(color: Colors.green, width: 4),
                            ),
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Colors.green, width: 4),
                              right: BorderSide(color: Colors.green, width: 4),
                            ),
                            borderRadius: BorderRadius.only(
                              bottomRight: Radius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Instructions
              Positioned(
                bottom: 100,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Letakkan kod QR atau MyKad dalam kotak imbasan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Manual input button
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 40),
                      child: OutlinedButton.icon(
                        onPressed: _manualInput,
                        icon: const Icon(Icons.keyboard, color: Colors.white),
                        label: const Text(
                          'Input Manual',
                          style: TextStyle(color: Colors.white),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

void _foundBarcode(String barcode) {
  if (!_screenOpened) {
    _screenOpened = true;
    
    // Vibrate for feedback
    HapticFeedback.mediumImpact();
    
    // Show success dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Kod Berjaya Diimbas'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              barcode,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _screenOpened = false;
            },
            child: const Text('Imbas Semula'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, barcode);
            },
            child: const Text('Gunakan'),
          ),
        ],
      ),
    );
  }
}

void _manualInput() {
  final controller = TextEditingController();
  
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Input Manual'),
      content: TextField(
        controller: controller,
        decoration: const InputDecoration(
          labelText: 'Masukkan kod',
          hintText: 'Contoh: QAR2025 atau 123456-01-1234',
        ),
        textCapitalization: TextCapitalization.characters,
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (controller.text.trim().isNotEmpty) {
              Navigator.pop(context);
              Navigator.pop(context, controller.text.trim());
            }
          },
          child: const Text('Gunakan'),
        ),
      ],
    ),
  );
}

@override
void dispose() {
  cameraController.dispose();
  super.dispose();
}
}
        