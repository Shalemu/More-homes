import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/property_model.dart';
import '../providers/property_provider.dart';
import '../services/property_services.dart';
import '../theme/app_color.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widget/app_image.dart';
import '../widget/top_notification.dart';
import 'map_picker.dart';

/// Create a property, or edit one when [property] is given.
/// Images are uploaded as multipart files (no base64).
class UploadPropertyScreen extends StatefulWidget {
  const UploadPropertyScreen({super.key, this.property});

  final PropertyModel? property;

  @override
  State<UploadPropertyScreen> createState() => _UploadPropertyScreenState();
}

class _CostRow {
  _CostRow({String name = '', String amount = ''})
      : name = TextEditingController(text: name),
        amount = TextEditingController(text: amount);

  final TextEditingController name;
  final TextEditingController amount;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _UploadPropertyScreenState extends State<UploadPropertyScreen> {
  static const _maxImages = 10;

  final _form = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final PropertyModel? _editing = widget.property;
  bool get _isEdit => _editing != null;

  late final _name = TextEditingController(text: _editing?.name);
  late final _price = TextEditingController(
    text: _editing == null ? '' : Fmt.toDouble(_editing.price).toStringAsFixed(0),
  );
  late final _address = TextEditingController(text: _editing?.address);
  late final _description = TextEditingController(text: _editing?.description);

  late String? _type = _editing?.type;
  late String? _category = _editing?.category;
  late String? _region = _editing?.region;
  late String? _district = _editing?.district;
  late double? _lat = double.tryParse(_editing?.latitude ?? '');
  late double? _lng = double.tryParse(_editing?.longitude ?? '');

  late final List<PropertyImage> _existing = [...?_editing?.gallery];
  final List<File> _newImages = [];

  late final Set<String> _facilities = {...?_editing?.facilities};
  List<String> _facilityOptions = PropertyOptions.facilities.keys.toList();

  late final List<_CostRow> _costs = [
    for (final c in _editing?.costs ?? const <PropertyCost>[])
      _CostRow(name: c.name, amount: c.amount.toStringAsFixed(0)),
  ];

  bool _saving = false;

  int get _imageCount => _existing.length + _newImages.length;

  @override
  void initState() {
    super.initState();
    _loadFacilities();
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _address, _description]) {
      c.dispose();
    }
    for (final c in _costs) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadFacilities() async {
    final server = await context.read<PropertyProvider>().fetchFacilities();
    if (!mounted || server.isEmpty) return;
    setState(() => _facilityOptions = {...server, ..._facilities}.toList());
  }

  Future<void> _pickImages() async {
    final remaining = _maxImages - _imageCount;
    if (remaining <= 0) {
      TopNotification.error(context, 'You can add up to $_maxImages photos');
      return;
    }
    // Resize on device: faster uploads and less data for the user.
    final picked = await _picker.pickMultiImage(maxWidth: 1920, maxHeight: 1920, imageQuality: 80, limit: remaining);
    if (picked.isEmpty) return;
    setState(() => _newImages.addAll(picked.take(remaining).map((x) => File(x.path))));
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const MapPickerScreen()),
    );
    if (result == null) return;
    setState(() {
      _lat = (result['latitude'] as num?)?.toDouble();
      _lng = (result['longitude'] as num?)?.toDouble();
      _region = (result['region'] ?? '').toString();
      _district = (result['district'] ?? '').toString();
      final address = (result['address'] ?? '').toString();
      if (address.isNotEmpty) _address.text = address;
    });
  }

  double get _total =>
      Fmt.toDouble(_price.text) + _costs.fold<double>(0, (sum, c) => sum + Fmt.toDouble(c.amount.text));

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      TopNotification.error(context, 'Please fill in the highlighted fields');
      return;
    }
    if (_imageCount == 0) {
      TopNotification.error(context, 'Add at least one photo');
      return;
    }

    final form = PropertyForm(
      name: _name.text,
      type: _type!,
      category: _category!,
      price: Fmt.toDouble(_price.text).toStringAsFixed(2),
      address: _address.text,
      description: _description.text,
      region: _region,
      district: _district,
      latitude: _lat,
      longitude: _lng,
      facilities: _facilities.toList(),
      costs: _costs
          .where((c) => c.name.text.trim().isNotEmpty)
          .map((c) => PropertyCost(name: c.name.text.trim(), amount: Fmt.toDouble(c.amount.text)))
          .toList(),
      newImages: _newImages,
      keepImageIds: _isEdit ? _existing.map((e) => e.id).whereType<int>().toList() : null,
    );

    setState(() => _saving = true);
    final provider = context.read<PropertyProvider>();
    final result = _isEdit ? await provider.updateProperty(_editing!.uuid, form) : await provider.createProperty(form);
    if (!mounted) return;
    setState(() => _saving = false);

    if (!result.success) {
      final firstError = result.errors?.values.firstOrNull;
      TopNotification.error(
        context,
        firstError is List && firstError.isNotEmpty ? firstError.first.toString() : result.message,
      );
      return;
    }
    TopNotification.success(context, _isEdit ? 'Property updated' : 'Your property is live!');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit property' : 'List a property')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            _section('Photos', 'Add up to $_maxImages photos. The first one is the cover.'),
            _photos(),
            _section('Basics', null),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Modern 2 bedroom apartment'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Title is required' : null,
            ),
            const SizedBox(height: 14),
            const Text('Category', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _choiceField(PropertyOptions.categories, _category, (v) => setState(() => _category = v), 'category'),
            const SizedBox(height: 14),
            const Text('Type', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _choiceField(PropertyOptions.types, _type, (v) => setState(() => _type = v), 'type',
                icons: PropertyOptions.typeIcons),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'Rooms, surroundings, rules...',
                alignLabelWithHint: true,
              ),
            ),
            _section('Location', null),
            Card(
              child: ListTile(
                onTap: _pickLocation,
                leading: const Icon(Icons.location_on_rounded, color: AppColors.primary),
                title: Text(
                  _lat == null ? 'Pick on map' : [_district, _region].where((e) => (e ?? '').isNotEmpty).join(', '),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(_lat == null ? 'Helps tenants find you' : 'Tap to change'),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.signpost_outlined)),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Address is required' : null,
            ),
            _section('Pricing', null),
            TextFormField(
              controller: _price,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _category == 'Sale' ? 'Price' : 'Price${Fmt.period(_category ?? '')}',
                prefixText: 'TZS ',
              ),
              validator: (v) => Fmt.toDouble(v) <= 0 ? 'Enter a price' : null,
            ),
            const SizedBox(height: 10),
            ..._costs.asMap().entries.map((e) => _costRow(e.key, e.value)),
            TextButton.icon(
              onPressed: () => setState(() => _costs.add(_CostRow())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add other cost (service charge, deposit...)'),
            ),
            if (_costs.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(
                      Fmt.money(_total),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            _section('Facilities', null),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _facilityOptions.map((f) {
                final selected = _facilities.contains(f);
                return FilterChip(
                  selected: selected,
                  avatar: Icon(
                    PropertyOptions.facilityIcon(f),
                    size: 18,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                  showCheckmark: false,
                  label: Text(f),
                  labelStyle: TextStyle(color: selected ? Colors.white : AppColors.textPrimary),
                  onSelected: (on) => setState(() => on ? _facilities.add(f) : _facilities.remove(f)),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      ),
                      SizedBox(width: 12),
                      Text('Uploading...'),
                    ],
                  )
                : Text(_isEdit ? 'Save changes' : 'Publish property'),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, String? subtitle) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ),
          ],
        ),
      );

  Widget _choiceField(
    List<String> options,
    String? value,
    ValueChanged<String> onChanged,
    String name, {
    Map<String, IconData> icons = const {},
  }) {
    return FormField<String>(
      initialValue: value,
      validator: (_) => value == null ? 'Choose a $name' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((o) {
              final selected = o == value;
              return ChoiceChip(
                selected: selected,
                showCheckmark: false,
                avatar: icons[o] == null
                    ? null
                    : Icon(icons[o], size: 18, color: selected ? Colors.white : AppColors.textSecondary),
                label: Text(o),
                labelStyle: TextStyle(color: selected ? Colors.white : AppColors.textPrimary),
                onSelected: (_) {
                  onChanged(o);
                  state.didChange(o);
                },
              );
            }).toList(),
          ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(state.errorText!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _photos() {
    final tiles = <Widget>[
      for (var i = 0; i < _existing.length; i++)
        _PhotoTile(
          cover: i == 0,
          onRemove: () => setState(() => _existing.removeAt(i)),
          child: AppImage(_existing[i].url),
        ),
      for (var i = 0; i < _newImages.length; i++)
        _PhotoTile(
          cover: _existing.isEmpty && i == 0,
          onRemove: () => setState(() => _newImages.removeAt(i)),
          child: Image.file(_newImages[i], fit: BoxFit.cover, cacheWidth: 300),
        ),
      if (_imageCount < _maxImages)
        InkWell(
          onTap: _pickImages,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: .3)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                const SizedBox(height: 6),
                Text(
                  '$_imageCount/$_maxImages',
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: tiles,
    );
  }

  Widget _costRow(int index, _CostRow row) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: row.name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Cost name'),
                validator: (v) => (v ?? '').trim().isEmpty && row.amount.text.isNotEmpty ? 'Name it' : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: row.amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _costs.removeAt(index).dispose()),
              icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.danger),
            ),
          ],
        ),
      );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.child, required this.onRemove, this.cover = false});

  final Widget child;
  final VoidCallback onRemove;
  final bool cover;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (cover)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                child: const Text('Cover', style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          Positioned(
            right: 4,
            top: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
