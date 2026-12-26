import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../bloc/preferences/preferences_cubit.dart';
import '../../bloc/session/session_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../location/location_picker_screen.dart';
import 'profile_photo.dart';
import 'saved_addresses_screen.dart';
import 'user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    this.photoPicker = const ProfilePhotoPicker(),
  });

  /// Where pictures come from. Swappable so tests need no camera.
  final ProfilePhotoPicker photoPicker;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: context.read<SessionBloc>().state.name,
  );
  late final ProfileDetails _initial = context
      .read<PreferencesCubit>()
      .state
      .profile;
  late final _email = TextEditingController(text: _initial.email);
  late final _altPhone = TextEditingController(text: _initial.altPhone);
  late DateTime? _birthDate = _initial.birthDate;
  late String _gender = _initial.gender;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _altPhone.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final prefs = context.read<PreferencesCubit>();
    final hasPhoto = prefs.state.profile.photoPath != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                ),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    final old = prefs.state.profile.photoPath;
    try {
      if (choice == 'remove') {
        prefs.setPhoto(null);
        await widget.photoPicker.discard(old);
        return;
      }
      final path = await widget.photoPicker.pick(
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (path == null) return;
      prefs.setPhoto(path);
      await widget.photoPicker.discard(old);
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Could not get that photo. Check the app has '
          'permission to use the camera or photos.',
        );
      }
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 25),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _changeAddress() async {
    final session = context.read<SessionBloc>();
    final saved = context.read<PreferencesCubit>().state.addresses;
    final choice = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'Change address',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              for (final a in saved)
                ListTile(
                  leading: const Icon(Icons.bookmark_border_rounded),
                  title: Text(a.label),
                  subtitle: Text(a.address),
                  onTap: () => Navigator.pop(sheet, a),
                ),
              ListTile(
                leading: const Icon(Icons.my_location_rounded),
                title: const Text('Use current location'),
                onTap: () => Navigator.pop(sheet, 'current'),
              ),
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: const Text('Choose on map'),
                onTap: () => Navigator.pop(sheet, 'map'),
              ),
              ListTile(
                leading: const Icon(Icons.edit_location_alt_outlined),
                title: const Text('Manage saved addresses'),
                onTap: () => Navigator.pop(sheet, 'manage'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice is SavedAddress) {
      session.add(SessionLocationChanged(choice.label, choice.address));
    } else if (choice == 'manage') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SavedAddressesScreen()),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              LocationPickerScreen(startAtCurrentLocation: choice == 'current'),
        ),
      );
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionBloc>();
    final name = _name.text.trim();
    if (name != session.state.name) session.add(SessionNameChanged(name));

    final prefs = context.read<PreferencesCubit>();
    prefs.setProfile(
      prefs.state.profile.copyWith(
        email: _email.text.trim(),
        altPhone: _altPhone.text.trim(),
        gender: _gender,
        birthDate: _birthDate,
        clearBirthDate: _birthDate == null,
      ),
    );
    Navigator.pop(context);
    showAppSnack(context, 'Profile updated.');
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionBloc>().state;
    final phone = session.phone.isEmpty
        ? 'Signed in with Google'
        : '${session.countryCode} ${session.phone}';

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: GestureDetector(
                onTap: _changePhoto,
                child: Stack(
                  children: [
                    UserAvatar(radius: 52, background: AppColors.tintSurface),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.photo_camera_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _changePhoto,
                child: const Text('Change photo'),
              ),
            ),
            const SizedBox(height: 8),
            _Heading('PERSONAL'),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickBirthDate,
              borderRadius: BorderRadius.circular(AppRadius.button),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Date of birth',
                  suffixIcon: _birthDate == null
                      ? const Icon(Icons.calendar_today_outlined, size: 20)
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => setState(() => _birthDate = null),
                        ),
                ),
                child: Text(
                  _birthDate == null
                      ? 'Not set'
                      : '${_birthDate!.day} ${kMonthNames[_birthDate!.month - 1]} '
                            '${_birthDate!.year}',
                  style: TextStyle(
                    color: _birthDate == null
                        ? AppColors.faint
                        : AppColors.text,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in ProfileDetails.kGenders)
                  ChoiceChip(
                    label: Text(g),
                    selected: _gender == g,
                    onSelected: (on) => setState(() => _gender = on ? g : ''),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _Heading('CONTACT'),
            TextFormField(
              initialValue: phone,
              enabled: false,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              inputFormatters: [LengthLimitingTextInputFormatter(254)],
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
                    ? null
                    : 'Enter a valid email';
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _altPhone,
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Alternate phone (optional)',
              ),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                return digits.length >= 10 && digits.length <= 13
                    ? null
                    : 'Enter a valid phone number';
              },
            ),
            const SizedBox(height: 8),
            _Heading('DELIVERY ADDRESS'),
            AppCard(
              onTap: _changeAddress,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const SoftIconBox(
                    Icons.location_on_outlined,
                    size: 42,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.addressChosen
                              ? session.location
                              : 'No address chosen',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.addressChosen
                              ? session.address
                              : 'Choose where to deliver.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'CHANGE',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        actionLabel: 'Save changes',
        onAction: _save,
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: AppColors.muted,
      ),
    ),
  );
}
