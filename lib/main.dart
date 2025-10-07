// lib/main.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart' as qr_flutter;

void main() {
  runApp(const MyApp());
}

// ======================
// MODEL
// ======================
class Letter {
  final String id;
  final String number;
  final String type;
  final String name;
  final String nik;
  final String content;
  final DateTime createdAt;
  final String createdByRole;

  Letter({
    required this.id,
    required this.number,
    required this.type,
    required this.name,
    required this.nik,
    required this.content,
    required this.createdAt,
    required this.createdByRole,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'type': type,
        'name': name,
        'nik': nik,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'createdByRole': createdByRole,
      };

  factory Letter.fromJson(Map<String, dynamic> j) => Letter(
        id: j['id'],
        number: j['number'],
        type: j['type'],
        name: j['name'],
        nik: j['nik'],
        content: j['content'],
        createdAt: DateTime.parse(j['createdAt']),
        createdByRole: j['createdByRole'],
      );
}

// ======================
// APP STATE
// ======================
class AppState extends ChangeNotifier {
  String? role;
  List<Letter> letters = [];
  SharedPreferences? _prefs;

  AppState() {
    _load();
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs?.getString('letters');
    if (raw != null) {
      final arr = jsonDecode(raw) as List<dynamic>;
      letters = arr.map((e) => Letter.fromJson(e)).toList();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final raw = jsonEncode(letters.map((e) => e.toJson()).toList());
    await _prefs?.setString('letters', raw);
  }

  void loginAs(String selectedRole) {
    role = selectedRole;
    notifyListeners();
  }

  void logout() {
    role = null;
    notifyListeners();
  }

  String generateNumber(String type) {
    final date = DateTime.now();
    final count = letters
            .where((l) =>
                l.type == type &&
                l.createdAt.year == date.year &&
                l.createdAt.month == date.month)
            .length +
        1;
    return '${type.toUpperCase()}/${date.year}/${date.month}/${count.toString().padLeft(3, '0')}';
  }

  Future<void> createLetter({
    required String type,
    required String name,
    required String nik,
    required String content,
  }) async {
    final id = const Uuid().v4();
    final number = generateNumber(type);
    final letter = Letter(
      id: id,
      number: number,
      type: type,
      name: name,
      nik: nik,
      content: content,
      createdAt: DateTime.now(),
      createdByRole: role ?? 'unknown',
    );
    letters.insert(0, letter);
    await _save();
    notifyListeners();
  }

  Future<void> deleteLetter(String id) async {
    letters.removeWhere((l) => l.id == id);
    await _save();
    notifyListeners();
  }
}

// ======================
// MAIN APP
// ======================
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  final List<Map<String, String>> roles = const [
    {'key': 'sekdes', 'label': 'Sekretaris Desa (Sekdes)'},
    {'key': 'kaur_umum', 'label': 'Kaur Umum'},
    {'key': 'kaur_pemerintahan', 'label': 'Kaur Pemerintahan'},
    {'key': 'kasi_pelayanan', 'label': 'Kasi Pelayanan'},
    {'key': 'kepala_desa', 'label': 'Kepala Desa'},
    {'key': 'staf', 'label': 'Staf Desa'},
  ];

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Aplikasi Surat Desa',
        theme: ThemeData(primarySwatch: Colors.green),
        home: Consumer<AppState>(
          builder: (context, state, _) {
            if (state.role == null) {
              return LoginPage(roles: roles);
            } else {
              return const DashboardPage();
            }
          },
        ),
      ),
    );
  }
}

// ======================
// LOGIN PAGE
// ======================
class LoginPage extends StatefulWidget {
  final List<Map<String, String>> roles;
  const LoginPage({super.key, required this.roles});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String? selectedRole;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login - Aplikasi Surat Desa')),
      body: Center(
        child: Card(
          margin: const EdgeInsets.all(20),
          child: Container(
            width: 420,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Pilih Role untuk Login', style: TextStyle(fontSize: 18)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  items: widget.roles
                      .map((r) => DropdownMenuItem(value: r['key'], child: Text(r['label']!)))
                      .toList(),
                  onChanged: (v) => setState(() => selectedRole = v),
                  hint: const Text('Pilih role'),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.login),
                  label: const Text('Login'),
                  onPressed: selectedRole == null
                      ? null
                      : () => Provider.of<AppState>(context, listen: false).loginAs(selectedRole!),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================
// DASHBOARD
// ======================
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int selectedIndex = 0;
  final pages = const ['Buat Surat', 'Daftar Surat', 'Arsip & Ekspor'];

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Dashboard - Role: ${state.role ?? '-'}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => state.logout(),
          )
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: (i) => setState(() => selectedIndex = i),
            labelType: NavigationRailLabelType.all,
            destinations: pages
                .map((p) => NavigationRailDestination(
                      icon: const Icon(Icons.arrow_right),
                      selectedIcon: const Icon(Icons.check),
                      label: Text(p),
                    ))
                .toList(),
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(
            child: IndexedStack(
              index: selectedIndex,
              children: const [
                CreateLetterPage(),
                LetterListPage(),
                ArchivePage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================
// CREATE LETTER
// ======================
class CreateLetterPage extends StatefulWidget {
  const CreateLetterPage({super.key});

  @override
  State<CreateLetterPage> createState() => _CreateLetterPageState();
}

class _CreateLetterPageState extends State<CreateLetterPage> {
  final _formKey = GlobalKey<FormState>();
  String? _type;
  String? _name;
  String? _nik;
  String? _content;
  final List<String> templates = [
    'SKU (UMKM)',
    'Keterangan Domisili',
    'Pindah Domisili',
    'Keterangan Lahir'
  ];

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Buat Surat Baru', style: TextStyle(fontSize: 18)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _type,
                  items: templates
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v),
                  validator: (v) => v == null ? 'Pilih template' : null,
                  decoration: const InputDecoration(labelText: 'Jenis Surat'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Nama Pemohon'),
                  onSaved: (v) => _name = v,
                  validator: (v) => (v == null || v.isEmpty) ? 'Masukkan nama' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'NIK'),
                  onSaved: (v) => _nik = v,
                  validator: (v) => (v == null || v.isEmpty) ? 'Masukkan NIK' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Isi / Keterangan'),
                  maxLines: 4,
                  onSaved: (v) => _content = v,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan'),
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      _formKey.currentState!.save();
                      await state.createLetter(
                        type: _type!,
                        name: _name!,
                        nik: _nik!,
                        content: _content ?? '',
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Surat berhasil dibuat')),
                      );
                      _formKey.currentState!.reset();
                      setState(() => _type = null);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================
// LIST SURAT (DIRAPIKAN)
// ======================
class LetterListPage extends StatelessWidget {
  const LetterListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    final letters = state.letters;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: letters.isEmpty
          ? const Center(child: Text('Belum ada surat dibuat'))
          : ListView.builder(
              itemCount: letters.length,
              itemBuilder: (_, i) {
                final l = letters[i];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(l.type,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                            ),
                            Text(
                              "${l.createdAt.day}/${l.createdAt.month}/${l.createdAt.year}",
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                        const Divider(),
                        Table(
                          columnWidths: const {
                            0: FixedColumnWidth(100),
                            1: FlexColumnWidth(),
                          },
                          children: [
                            _buildRow('Nomor', l.number),
                            _buildRow('Nama', l.name),
                            _buildRow('NIK', l.nik),
                            _buildRow('Keterangan', l.content),
                            _buildRow('Dibuat oleh', l.createdByRole),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.picture_as_pdf),
                              onPressed: () async {
                                final pdf = await _createPdf(l);
                                await Printing.layoutPdf(
                                    onLayout: (_) async => pdf);
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.qr_code),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('QR Validasi Surat'),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        qr_flutter.QrImageView(
                                          data: l.id,
                                          size: 180,
                                        ),
                                        Text(l.id,
                                            style: const TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey)),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Tutup'))
                                    ],
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => state.deleteLetter(l.id),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                );
              }),
    );
  }

  TableRow _buildRow(String label, String value) => TableRow(children: [
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('$label:',
                style:
                    const TextStyle(fontWeight: FontWeight.w500, fontSize: 13))),
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(value,
                style: const TextStyle(fontSize: 13),
                overflow: TextOverflow.ellipsis,
                maxLines: 2)),
      ]);

  Future<Uint8List> _createPdf(Letter l) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
                child: pw.Text('SURAT ${l.type}',
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 18))),
            pw.SizedBox(height: 20),
            pw.Text('Nomor: ${l.number}'),
            pw.Text('Nama: ${l.name}'),
            pw.Text('NIK: ${l.nik}'),
            pw.SizedBox(height: 16),
            pw.Text('Isi Surat:'),
            pw.Text(l.content),
            pw.Spacer(),
            pw.Text('Dibuat oleh: ${l.createdByRole}'),
            pw.BarcodeWidget(
                data: l.id,
                barcode: pw.Barcode.qrCode(),
                width: 100,
                height: 100),
          ],
        ),
      ),
    );
    return pdf.save();
  }
}

// ======================
// ARCHIVE PAGE
// ======================
class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key});

  Future<void> exportCsv(List<Letter> letters) async {
    final header =
        ['id', 'number', 'type', 'name', 'nik', 'content', 'createdAt', 'createdByRole'];
    final csv = StringBuffer();
    csv.writeln(header.join(','));
    for (final l in letters) {
      csv.writeln(
          '"${l.id}","${l.number}","${l.type}","${l.name}","${l.nik}","${l.content.replaceAll('\n', ' ')}","${l.createdAt.toIso8601String()}","${l.createdByRole}"');
    }

    final doc = pw.Document();
    doc.addPage(pw.Page(build: (ctx) => pw.Text(csv.toString())));
    final bytes = await doc.save();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    final letters = state.letters;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Arsip & Ekspor', style: TextStyle(fontSize: 18)),
          const SizedBox(height: 12),
          Text('Jumlah surat tersimpan: ${letters.length}'),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Export CSV via PDF'),
            onPressed: letters.isEmpty ? null : () => exportCsv(letters),
          ),
        ],
      ),
    );
  }
}
