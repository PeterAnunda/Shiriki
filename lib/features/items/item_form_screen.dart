import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/validators.dart';
import '../../data/item_repository.dart';
import '../../data/photo_uploader.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

/// Posting a new item, or editing one when [itemId] is set.
class ItemFormScreen extends ConsumerWidget {
  const ItemFormScreen({super.key, this.itemId});
  final String? itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = itemId;
    if (id == null) return const _ItemForm(existing: null);
    return ref.watch(itemProvider(id)).when(
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: friendlyError(e))),
          data: (item) => item == null
              ? Scaffold(
                  appBar: AppBar(),
                  body: const EmptyState(icon: Icons.search_off, title: 'This item is gone', message: ''),
                )
              : _ItemForm(existing: item),
        );
  }
}

class _ItemForm extends ConsumerStatefulWidget {
  const _ItemForm({required this.existing});
  final Item? existing;

  @override
  ConsumerState<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<_ItemForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late ItemCategory _category;
  late ItemMode _mode;
  late List<String> _keptUrls;
  final List<PickedPhoto> _newPhotos = [];
  bool _saving = false;
  String? _step;

  bool get _editing => widget.existing != null;
  int get _photoCount => _keptUrls.length + _newPhotos.length;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _description = TextEditingController(text: e?.description ?? '');
    _category = e?.category ?? ItemCategory.tools;
    _mode = e?.mode ?? ItemMode.lend;
    _keptUrls = [...?e?.photoUrls];
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Lets the person take a photo with the camera or pick some from their gallery.
  Future<void> _addPhotos() async {
    final room = Validators.maxPhotos - _photoCount;
    if (room <= 0) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(room == 1 ? 'Choose from gallery' : 'Choose from gallery (up to $room)'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picker = ImagePicker();
    try {
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final shot = await picker.pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.rear,
          imageQuality: 75,
          maxWidth: 1600,
          maxHeight: 1600,
        );
        files = shot == null ? const [] : [shot];
      } else {
        files = await picker.pickMultiImage(imageQuality: 75, maxWidth: 1600, maxHeight: 1600);
      }
      for (final f in files.take(room)) {
        final bytes = await f.readAsBytes();
        final type = f.mimeType ?? _guessType(f.name);
        if (!mounted) return;
        setState(() => _newPhotos.add(PickedPhoto(bytes, type)));
      }
      if (files.length > room && mounted) {
        showMessage(context, 'Only ${Validators.maxPhotos} photos per item. Extra photos were left out.');
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          source == ImageSource.camera
              ? 'Couldn\'t open the camera. Check that Shiriki is allowed to use it.'
              : 'Couldn\'t open your photos. Check the app\'s permissions.',
        );
      }
    }
  }

  String _guessType(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.heic') || n.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final profile = ref.read(myProfileProvider).value;
    if (profile == null) return;
    final draft = ItemDraft(
      title: _title.text,
      description: _description.text,
      category: _category,
      mode: _mode,
    );
    final repo = ref.read(itemRepositoryProvider);
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      if (existing == null) {
        final id = await repo.create(
          owner: profile,
          draft: draft,
          photos: _newPhotos,
          onProgress: (step) {
            if (mounted) setState(() => _step = step);
          },
        );
        if (!mounted) return;
        showMessage(context, 'Posted. Neighbours can see it now.');
        context.pushReplacement('/items/$id');
      } else {
        await repo.update(
          item: existing,
          draft: draft,
          keptUrls: _keptUrls,
          newPhotos: _newPhotos,
          onProgress: (step) {
            if (mounted) setState(() => _step = step);
          },
        );
        if (!mounted) return;
        showMessage(context, 'Changes saved');
        context.pop();
      }
    } on SaveTimeoutException catch (e) {
      if (!mounted) return;
      showMessage(context, e.toString());
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _step = null;
        });
        showMessage(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit item' : 'Post an item')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Photos', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text('Up to ${Validators.maxPhotos}. Clear photos get more requests.', style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              _photoStrip(theme),
              const SizedBox(height: 24),
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                maxLength: Validators.titleMax,
                decoration: const InputDecoration(labelText: 'What is it?', hintText: 'Cordless drill'),
                validator: Validators.title,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                maxLength: Validators.descriptionMax,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                  hintText: 'Condition, what\'s included, when you\'re usually around',
                  alignLabelWithHint: true,
                ),
                validator: Validators.description,
              ),
              const SizedBox(height: 16),
              Text('Lend it or give it away?', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<ItemMode>(
                segments: [
                  for (final m in ItemMode.values) ButtonSegment(value: m, label: Text(m.choice)),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 24),
              Text('Category', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in ItemCategory.values)
                    ChoiceChip(
                      avatar: Icon(c.icon, size: 18),
                      label: Text(c.label),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Neighbours see your first name and area. Your email stays private.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? (_step ?? 'Saving…') : (_editing ? 'Save changes' : 'Post item')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoStrip(ThemeData theme) {
    Widget tile(Widget image, VoidCallback onRemove) => Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(width: 96, height: 96, child: image),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _saving ? null : onRemove,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 16, color: Colors.white, semanticLabel: 'Remove photo'),
                  ),
                ),
              ),
            ),
          ],
        );

    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final url in _keptUrls)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: tile(ItemPhoto(url: url, category: _category),
                  () => setState(() => _keptUrls.remove(url))),
            ),
          for (final p in _newPhotos)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: tile(Image.memory(p.bytes, fit: BoxFit.cover), () => setState(() => _newPhotos.remove(p))),
            ),
          if (_photoCount < Validators.maxPhotos)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _saving ? null : _addPhotos,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined, color: theme.colorScheme.primary),
                    const SizedBox(height: 4),
                    Text('Add', style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
