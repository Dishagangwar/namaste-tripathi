import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../bloc/catalog/catalog_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/backend.dart';
import '../../data/listings.dart';

const _maxPhotos = 6;

Future<List<ListingPhoto>> _pickFromGallery() async {
  final picked = await ImagePicker().pickMultiImage(
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  return [
    for (final file in picked)
      (
        bytes: await file.readAsBytes(),
        extension: switch (file.name.split('.').last.toLowerCase()) {
          'png' => 'png',
          'webp' => 'webp',
          _ => 'jpg',
        },
      ),
  ];
}

/// The form an owner fills in to put their property up for sale or rent.
class ListPropertyScreen extends StatefulWidget {
  const ListPropertyScreen({super.key, this.pickPhotos = _pickFromGallery});

  /// Swapped out in tests, where there is no gallery to open.
  final Future<List<ListingPhoto>> Function() pickPhotos;

  @override
  State<ListPropertyScreen> createState() => _ListPropertyScreenState();
}

class _ListPropertyScreenState extends State<ListPropertyScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _amount = TextEditingController();
  final _beds = TextEditingController();
  final _baths = TextEditingController();
  final _area = TextEditingController();
  final _phone = TextEditingController();
  final _description = TextEditingController();
  final List<ListingPhoto> _photos = [];
  bool _forRent = false;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [
      _title,
      _location,
      _amount,
      _beds,
      _baths,
      _area,
      _phone,
      _description,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhotos() async {
    try {
      final picked = await widget.pickPhotos();
      if (!mounted) return;
      setState(() => _photos.addAll(picked.take(_maxPhotos - _photos.length)));
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open your photos.');
    }
  }

  Future<void> _publish() async {
    if (!_form.currentState!.validate()) return;
    if (_photos.isEmpty) {
      showAppSnack(context, 'Add at least one photo.');
      return;
    }
    setState(() => _sending = true);
    final error = await Backend.listings().publish(
      ListingDraft(
        title: _title.text.trim(),
        location: _location.text.trim(),
        description: _description.text.trim(),
        forRent: _forRent,
        amount: int.parse(_amount.text),
        beds: int.parse(_beds.text),
        baths: int.parse(_baths.text),
        area: int.parse(_area.text),
        phone: _phone.text.trim(),
        photos: _photos,
      ),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      showAppSnack(context, error);
      return;
    }
    context.read<CatalogBloc>().add(const CatalogRefreshed());
    showAppSnack(context, 'Your property is listed.');
    Navigator.of(context).pop();
  }

  Widget _text(
    TextEditingController controller,
    String label, {
    required String? Function(String) check,
    TextInputType? keyboard,
    int lines = 1,
    int? maxLength,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      maxLines: lines,
      maxLength: maxLength,
      inputFormatters: keyboard == TextInputType.number
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ]
          : null,
      decoration: InputDecoration(labelText: label, counterText: ''),
      validator: (v) => check((v ?? '').trim()),
    ),
  );

  static String? Function(String) _between(int low, int high) => (v) {
    final n = int.tryParse(v);
    return n == null || n < low || n > high ? 'Enter $low to $high' : null;
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('List your property')),
    body: Form(
      key: _form,
      // A Column, not a lazy list: every field must exist to be validated.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('For sale')),
                ButtonSegment(value: true, label: Text('For rent')),
              ],
              selected: {_forRent},
              onSelectionChanged: (v) => setState(() => _forRent = v.first),
            ),
            const SizedBox(height: 16),
            _text(
              _title,
              'Title',
              maxLength: 100,
              check: (v) => v.length < 3 ? 'Give it a title' : null,
            ),
            _text(
              _location,
              'Area and city',
              maxLength: 200,
              check: (v) => v.length < 3 ? 'Where is it?' : null,
            ),
            _text(
              _amount,
              _forRent ? 'Monthly rent (₹)' : 'Price (₹)',
              keyboard: TextInputType.number,
              // Rent is held in a 32-bit column.
              check: _between(1, _forRent ? 2000000000 : 9999999999),
            ),
            _text(
              _beds,
              'Bedrooms',
              keyboard: TextInputType.number,
              check: _between(0, 20),
            ),
            _text(
              _baths,
              'Bathrooms',
              keyboard: TextInputType.number,
              check: _between(0, 20),
            ),
            _text(
              _area,
              'Area (sq ft)',
              keyboard: TextInputType.number,
              check: _between(1, 1000000),
            ),
            _text(
              _phone,
              'Contact phone',
              keyboard: TextInputType.phone,
              check: (v) => RegExp(r'^\+?[0-9][0-9 -]{6,17}$').hasMatch(v)
                  ? null
                  : 'Enter a phone number',
            ),
            _text(
              _description,
              'Description',
              lines: 4,
              maxLength: 2000,
              check: (_) => null,
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (i, photo) in _photos.indexed)
                  GestureDetector(
                    onTap: () => setState(() => _photos.removeAt(i)),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            photo.bytes,
                            width: 84,
                            height: 84,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 84,
                              height: 84,
                              child: Icon(Icons.image_outlined),
                            ),
                          ),
                        ),
                        const Positioned(
                          top: 2,
                          right: 2,
                          child: Icon(Icons.cancel_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (_photos.length < _maxPhotos)
              OutlinedButton.icon(
                onPressed: _addPhotos,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add photos'),
              ),
            const SizedBox(height: 10),
            Text(
              'Anyone can see your listing. Your phone number is shown only '
              'to signed-in users.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _sending ? null : _publish,
              child: Text(_sending ? 'Publishing…' : 'Publish listing'),
            ),
          ],
        ),
      ),
    ),
  );
}
