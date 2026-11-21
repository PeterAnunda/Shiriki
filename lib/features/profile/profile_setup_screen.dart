import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo.dart';
import '../../core/places.dart';
import '../../core/validators.dart';
import '../../data/location_service.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

/// First-time profile setup, and editing the profile later.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.editing = false});
  final bool editing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  ApproxLocation? _location;
  String? _locationLabel;
  bool _locating = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(myProfileProvider).value;
    if (widget.editing && profile != null) {
      _name.text = profile.displayName;
      _area.text = profile.areaName;
      _location = ApproxLocation(profile.geohash, profile.lat, profile.lng);
      _locationLabel = 'Your current area';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _useDeviceLocation() async {
    setState(() => _locating = true);
    try {
      final loc = await ref.read(locationServiceProvider).currentApproximate();
      if (!mounted) return;
      setState(() {
        _location = loc;
        _locationLabel = 'Your location (to within about 1 km)';
      });
    } on LocationException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickTown() async {
    final town = await showModalBottomSheet<Place>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in kenyanTowns)
              ListTile(title: Text(t.name), onTap: () => Navigator.of(context).pop(t)),
          ],
        ),
      ),
    );
    if (town == null || !mounted) return;
    setState(() {
      _location = Geo.approximate(town.lat, town.lng);
      _locationLabel = town.name;
      if (_area.text.trim().isEmpty) _area.text = town.name;
    });
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    final location = _location;
    if (location == null) {
      showMessage(context, 'Set your location so we can show things near you.');
      return;
    }
    if (!valid) return;
    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).save(
            uid: user.uid,
            displayName: _name.text,
            areaName: _area.text,
            location: location,
            isNew: !widget.editing,
          );
      if (widget.editing && mounted) {
        showMessage(context, 'Profile saved');
        context.pop();
      }
      // A new profile makes the router move on to the home screen
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.editing ? 'Edit profile' : 'Set up your profile')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.editing) ...[
                      Text('Neighbours will see your first name and area, never your phone number.',
                          style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 24),
                    ],
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Your name', hintText: 'Amina'),
                      validator: Validators.displayName,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _area,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Your area',
                        hintText: 'Thika, Section 9',
                      ),
                      validator: Validators.areaName,
                    ),
                    const SizedBox(height: 24),
                    Text('Where should we look for items?', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text('We only save an approximate spot, about 1 km across.', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 12),
                    if (_locationLabel != null)
                      Card(
                        child: ListTile(
                          leading: Icon(Icons.place, color: theme.colorScheme.primary),
                          title: Text(_locationLabel!),
                        ),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _locating ? null : _useDeviceLocation,
                      icon: const Icon(Icons.my_location),
                      label: Text(_locating ? 'Finding you…' : 'Use my location'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _pickTown, child: const Text('Pick my town instead')),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving…' : (widget.editing ? 'Save changes' : 'Continue')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
