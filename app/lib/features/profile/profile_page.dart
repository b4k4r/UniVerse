import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/nav.dart';
import '../../app/services.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/uv.dart';
import '../../data/models/models.dart';
import '../../data/models/universities.dart';
import '../common/stored_image.dart';
import '../home/home_pages.dart';

/// `pages.profile` (signed-in version from upgrade.js).
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final p = s.store.profile;
    final uni = universityById(p.universityId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('My profile', onBack: () => s.nav.go(P.more)),
        UvCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Avatar(profile: p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: UvText.h2),
                        Text(p.semester, style: UvText.p),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final (k, v) in [
                ('University', uni?.name ?? ''),
                ('Degree', p.degree),
                ('Email', s.auth.email),
                ('Phone (optional)', p.phone),
                ('Birthday (optional)', p.birthday == null ? '' : fmtDate(p.birthday)),
              ])
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: UvColors.line)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Small(k),
                      Text(v.isEmpty ? 'Not added' : v, style: UvText.strong),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              UvButton('Edit profile', () => profileInfo(context), full: true),
            ],
          ),
        ),
        const SectionTitle('Account'),
        UvCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UvButton.secondary('Log out', () => s.logout(), full: true),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Recover access using your email and password.', style: UvText.p),
              ),
              UvButton.secondary('Delete account', () => _deleteAccount(context), full: true),
            ],
          ),
        ),
        const SectionTitle('Notifications'),
        UvButton.secondary('Notification settings', () => notificationSettings(context), full: true),
        const SectionTitle('Your data'),
        const Notice('Your account data syncs with your server.'),
        UvGrid(children: [UvButton.secondary('Export records', () => _export(context))]),
      ],
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final s = context.svc;
    if (!await confirmDialog(context, 'Permanently delete your account, personal data and uploaded files?')) return;
    try {
      await s.deleteAccount();
    } on UserError catch (e) {
      toast(e.message);
    }
  }

  /// `exportData()`: all records as JSON, saved/shared through the share sheet.
  Future<void> _export(BuildContext context) async {
    final st = context.svc.store;
    final data = <String, dynamic>{'profile': st.profile.m, for (final t in T.synced) t: st.rows(t)};
    final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(data)));
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/json', name: 'UniVerse-records.json')],
          fileNameOverrides: ['UniVerse-records.json'],
        ),
      );
    } catch (_) {
      toast("Sharing isn't available here.");
    }
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.profile});
  final Profile profile;
  @override
  Widget build(BuildContext context) {
    final id = profile.avatarFileId;
    return Container(
      width: 66,
      height: 66,
      decoration: const BoxDecoration(color: UvColors.lav, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: id != null
          ? SizedBox.expand(child: StoredImage(id, photo: false, fit: BoxFit.cover))
          : Text(
              profile.name.substring(0, 1).toUpperCase(),
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
            ),
    );
  }
}

/// `profileInfo()` — "Complete your profile".
Future<void> profileInfo(BuildContext context) {
  final s = context.svc;
  final p = s.store.profile;
  return showFormModal(
    context,
    title: 'Complete your profile',
    fields: [
      const FieldSpec('name', 'What is your full name?'),
      const FieldSpec('phone', 'Phone number (optional)', type: FieldType.tel, required: false),
      const FieldSpec('birthday', 'Birthday (optional)', type: FieldType.date, required: false),
      FieldSpec(
        'university',
        'Which university do you study at?',
        type: FieldType.select,
        required: false,
        options: [('', 'Select your university'), for (final u in universities) (u.id, u.name)],
      ),
      const FieldSpec('degree', 'What degree are you pursuing?', required: false),
      const FieldSpec('semester', 'Which semester are you in?', required: false),
      const FieldSpec('file', 'Profile picture', type: FieldType.file, required: false),
    ],
    values: {
      'name': p.m['name'] ?? '',
      'phone': p.phone,
      'birthday': p.birthday,
      'university': p.universityId ?? '',
      'degree': p.degree,
      'semester': p.semester,
    },
    onSubmit: (v) async {
      final x = {
        for (final k in ['name', 'phone', 'birthday', 'university', 'degree', 'semester'])
          k: (v[k] as String? ?? '').trim(),
      };
      if (x['name']!.isEmpty || x['university']!.isEmpty || x['degree']!.isEmpty || x['semester']!.isEmpty) {
        toast('Fill in your name, university, degree and semester.');
        return false;
      }
      String? avatar = p.avatarFileId;
      final file = v['file'] as PickedFile?;
      if (file != null) {
        final previous = avatar;
        avatar = await s.files.put(file, 'profile');
        if (previous != null) await s.files.delete(previous);
      }
      await s.store.saveProfile({
        'name': x['name'],
        'phone': x['phone'],
        'birthday': x['birthday']!.isEmpty ? null : x['birthday'],
        'university_id': x['university'],
        'degree': x['degree'],
        'semester': x['semester'],
        'avatar_path': avatar,
      });
      toast('Profile saved');
      return true;
    },
  );
}
