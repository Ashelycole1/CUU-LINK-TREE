import 'dart:async';

import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/util/image_pick.dart';
import 'package:event_tree/core/widgets/safe_network_image.dart';
import 'package:event_tree/data/models/profile.dart';
import 'package:event_tree/features/dashboard/application/dashboard_providers.dart';
import 'package:event_tree/features/page/presentation/widgets/host_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The longest page name the server takes. Mirrors `AppearanceAdmin`.
const int pageNameLimit = 60;

/// The longest bio the server takes.
const int bioLimit = 160;

/// The platforms in the order the web editor lists them.
const List<(SocialPlatform, String)> socialPlatforms = [
  (SocialPlatform.instagram, 'Instagram'),
  (SocialPlatform.x, 'X'),
  (SocialPlatform.tiktok, 'TikTok'),
  (SocialPlatform.youtube, 'YouTube'),
  (SocialPlatform.linkedin, 'LinkedIn'),
  (SocialPlatform.facebook, 'Facebook'),
  (SocialPlatform.whatsapp, 'WhatsApp'),
  (SocialPlatform.website, 'Website'),
];

/// The words and pictures on a host's page: name, bio, header image and
/// social links, the same fields as the web's Appearance page.
///
/// Typing is kept on the phone until Save, so a half-written bio never
/// shows up on the live page. The header image saves straight away,
/// like the picture above it.
class PageDetailsEditor extends ConsumerStatefulWidget {
  /// Edits [profile].
  const new({required this.profile, super.key});

  /// The page as last saved.
  final ProfileDto profile;

  @override
  ConsumerState<PageDetailsEditor> createState() => _PageDetailsEditorState();
}

class _PageDetailsEditorState extends ConsumerState<PageDetailsEditor> {
  late final TextEditingController _name;
  late final TextEditingController _bio;
  late final Map<SocialPlatform, TextEditingController> _socials;
  bool _busy = false;
  String? _error;
  String? _note;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _bio = TextEditingController();
    _socials = {
      for (final (platform, _) in socialPlatforms)
        platform: TextEditingController(),
    };
    _fill(widget.profile);
    for (final controller in [_name, _bio, ..._socials.values]) {
      controller.addListener(_changed);
    }
  }

  @override
  void didUpdateWidget(PageDetailsEditor old) {
    super.didUpdateWidget(old);
    // A save elsewhere (the picture, a theme) reloads the profile; keep
    // what is being typed unless nothing was changed.
    if (!_dirty(old.profile)) _fill(widget.profile);
  }

  @override
  void dispose() {
    for (final controller in [_name, _bio, ..._socials.values]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fill(ProfileDto profile) {
    _name.text = profile.displayName;
    _bio.text = profile.bio;
    for (final MapEntry(key: platform, value: controller) in _socials.entries) {
      controller.text = _urlOf(profile, platform);
    }
  }

  void _changed() => setState(() => _note = null);

  static String _urlOf(ProfileDto profile, SocialPlatform platform) =>
      profile.socials
          .where((link) => link.platform == platform)
          .map((link) => link.url)
          .firstOrNull ??
      '';

  bool _dirty(ProfileDto against) =>
      _name.text.trim() != against.displayName ||
      _bio.text.trim() != against.bio ||
      _socials.entries.any(
        (entry) => entry.value.text.trim() != _urlOf(against, entry.key),
      );

  Map<String, dynamic> _patch() => {
    'displayName': _name.text.trim(),
    'bio': _bio.text.trim(),
    'socials': [
      for (final (platform, _) in socialPlatforms)
        if (_socials[platform]!.text.trim().isNotEmpty)
          {'platform': platform.wire, 'url': _socials[platform]!.text.trim()},
    ],
  };

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Your page needs a name.');
      return;
    }
    await _run(() async {
      await ref.read(dashboardActionsProvider).updateProfile(_patch());
      return 'Saved. Your page shows it now.';
    });
  }

  Future<void> _pickHeader() => _run(() async {
    final picked = await ImagePick.fromGallery();
    if (picked == null) return null;
    final actions = ref.read(dashboardActionsProvider);
    final url = await actions.uploadImage(
      bytes: picked.bytes,
      contentType: picked.contentType,
    );
    await actions.updateProfile({'heroImageUrl': url});
    return 'Header image saved.';
  });

  Future<void> _removeHeader() => _run(() async {
    await ref.read(dashboardActionsProvider).updateProfile({
      'heroImageUrl': '',
    });
    return 'Header image removed.';
  });

  /// Runs [action], showing its message or what went wrong.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _note = null;
    });
    try {
      final note = await action();
      if (mounted) setState(() => _note = note);
    } on ImageTooLargeException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dirty = _dirty(widget.profile);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          maxLength: pageNameLimit,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Page name'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _bio,
          maxLength: bioLimit,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Bio',
            hintText: 'One or two lines about who you are',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _HeaderImage(
          url: widget.profile.heroImageUrl,
          busy: _busy,
          onPick: () => unawaited(_pickHeader()),
          onRemove: () => unawaited(_removeHeader()),
        ),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          header: true,
          child: const Text('Social links', style: AppType.title),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Shown as icons on your page. Leave a box empty to hide it.',
          style: AppType.caption.copyWith(color: context.colors.textMuted),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final (platform, label) in socialPlatforms)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: TextField(
              controller: _socials[platform],
              keyboardType: platform == SocialPlatform.whatsapp
                  ? TextInputType.text
                  : TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                prefixIcon: Icon(iconForPlatform(platform), size: 18),
                labelText: label,
                hintText: platform == SocialPlatform.whatsapp
                    ? 'https://wa.me/256…'
                    : 'https://…',
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              _error!,
              style: AppType.body.copyWith(color: context.colors.danger),
            ),
          ),
        if (_note != null && !dirty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              _note!,
              style: AppType.body.copyWith(color: context.colors.textMuted),
            ),
          ),
        FilledButton.icon(
          onPressed: dirty && !_busy ? () => unawaited(_save()) : null,
          icon: const Icon(LucideIcons.check, size: 18),
          label: Text(dirty ? 'Save details' : 'All changes saved'),
        ),
      ],
    );
  }
}

/// The wide picture behind the page header, with change and remove.
class _HeaderImage extends StatelessWidget {
  const new({
    required this.url,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final String url;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Header image', style: AppType.title),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Fills the background of your page header.',
        style: AppType.caption.copyWith(color: context.colors.textMuted),
      ),
      const SizedBox(height: AppSpacing.md),
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: AspectRatio(
          aspectRatio: 3,
          child: SafeNetworkImage(
            url: url,
            fallback: ColoredBox(
              color: context.colors.surfaceRaised,
              child: Center(
                child: Icon(
                  LucideIcons.image,
                  color: context.colors.textSubtle,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: busy ? null : onPick,
              icon: const Icon(LucideIcons.imagePlus, size: 16),
              label: Text(url.isEmpty ? 'Add header image' : 'Change'),
            ),
          ),
          if (url.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.md),
            TextButton(
              onPressed: busy ? null : onRemove,
              child: const Text('Remove'),
            ),
          ],
        ],
      ),
    ],
  );
}
