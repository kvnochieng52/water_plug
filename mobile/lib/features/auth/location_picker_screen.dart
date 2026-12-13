import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/mock/models.dart';
import '../../core/services/places_service.dart';

const _mapsApiKey = 'AIzaSyBl3dCvpVQUs04SOTCHgITw4Ts79-dRcfI';

/// Lets the user pick a branch location on Google Maps. The camera-centered
/// pin is reverse-geocoded to pre-fill the address field, which remains
/// editable in case the geocoded string is wrong.
///
/// Returns a [SupplierBranch] via Navigator.pop when the user taps "Save".
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial});

  /// If provided, the map opens at this branch's coordinates and the fields
  /// are pre-populated so the user can edit an existing pin.
  final SupplierBranch? initial;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  // Nairobi CBD as a sane default so the map has something to show if we
  // don't have a prior selection.
  static const _defaultCenter = LatLng(-1.2921, 36.8219);

  late final TextEditingController _label;
  late final TextEditingController _address;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _places = PlacesService(apiKey: _mapsApiKey);
  final Completer<GoogleMapController> _controller = Completer();

  late LatLng _pin;
  bool _looking = false;
  bool _searching = false;
  int _lookupVersion = 0;

  List<PlacePrediction> _suggestions = const [];
  int _suggestVersion = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.initial?.label ?? '');
    _address = TextEditingController(text: widget.initial?.address ?? '');
    _pin = widget.initial == null
        ? _defaultCenter
        : LatLng(widget.initial!.lat, widget.initial!.lng);
    if (widget.initial == null) {
      // Fill the address for the default location so the field isn't empty.
      _refreshAddress(_pin);
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () => _fetchSuggestions(q));
  }

  Future<void> _fetchSuggestions(String q) async {
    final version = ++_suggestVersion;
    setState(() => _searching = true);
    try {
      final results = await _places.autocomplete(q, countryBias: 'ke');
      if (!mounted || version != _suggestVersion) return;
      setState(() => _suggestions = results);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Search failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _pickSuggestion(PlacePrediction p) async {
    FocusScope.of(context).unfocus();
    _search.text = p.description;
    setState(() {
      _suggestions = const [];
      _searching = true;
    });
    try {
      final details = await _places.details(p.placeId);
      if (!mounted) return;
      final target = LatLng(details.lat, details.lng);
      _pin = target;
      _address.text = details.formattedAddress;
      final controller = await _controller.future;
      if (!mounted) return;
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(CameraPosition(target: target, zoom: 16)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not resolve place: $e')),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _refreshAddress(LatLng p) async {
    final version = ++_lookupVersion;
    setState(() => _looking = true);
    try {
      final results = await placemarkFromCoordinates(p.latitude, p.longitude);
      if (version != _lookupVersion || !mounted) return;
      final pm = results.isEmpty ? null : results.first;
      if (pm != null) {
        final parts = <String>[
          if ((pm.name ?? '').isNotEmpty) pm.name!,
          if ((pm.street ?? '').isNotEmpty &&
              pm.street != pm.name)
            pm.street!,
          if ((pm.subLocality ?? '').isNotEmpty) pm.subLocality!,
          if ((pm.locality ?? '').isNotEmpty) pm.locality!,
          if ((pm.administrativeArea ?? '').isNotEmpty) pm.administrativeArea!,
        ];
        _address.text = parts.join(', ');
      }
    } catch (_) {
      // Keep whatever was there; user can still type.
    } finally {
      if (mounted) setState(() => _looking = false);
    }
  }

  void _onCameraIdle() async {
    // Capture screen dimensions before awaiting so we don't touch BuildContext
    // after an async gap.
    final size = MediaQuery.of(context).size;
    final c = await _controller.future;
    if (!mounted) return;
    final target = await c.getLatLng(
      ScreenCoordinate(
        x: (size.width ~/ 2),
        y: (size.height ~/ 4),
      ),
    );
    _pin = target;
    _refreshAddress(target);
  }

  void _save() {
    final address = _address.text.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or confirm the address.')),
      );
      return;
    }
    Navigator.of(context).pop(
      SupplierBranch(
        label: _label.text.trim().isEmpty ? 'Branch' : _label.text.trim(),
        address: address,
        lat: _pin.latitude,
        lng: _pin.longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const brandGreen = Color(0xFF00A651);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Add location' : 'Edit location'),
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(target: _pin, zoom: 14),
                  myLocationButtonEnabled: true,
                  myLocationEnabled: false,
                  zoomControlsEnabled: false,
                  onCameraIdle: _onCameraIdle,
                  onMapCreated: (c) => _controller.complete(c),
                ),
                // Centered pin — stays fixed while the map moves under it.
                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.location_pin, size: 48, color: brandGreen),
                      SizedBox(height: 40),
                    ],
                  ),
                ),
                // Floating autocomplete search
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.white,
                        child: TextField(
                          controller: _search,
                          focusNode: _searchFocus,
                          textInputAction: TextInputAction.search,
                          onChanged: _onSearchChanged,
                          decoration: InputDecoration(
                            hintText: 'Search place or address…',
                            prefixIcon: _searching
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 20, height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  )
                                : const Icon(Icons.search),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      setState(() {
                                        _search.clear();
                                        _suggestions = const [];
                                      });
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 4),
                          ),
                        ),
                      ),
                      if (_suggestions.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(12),
                            color: Colors.white,
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxHeight: 280),
                              child: ListView.separated(
                                shrinkWrap: true,
                                padding: EdgeInsets.zero,
                                itemCount: _suggestions.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final p = _suggestions[i];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.place,
                                        color: Color(0xFF00A651)),
                                    title: Text(
                                      p.primaryText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: p.secondaryText.isEmpty
                                        ? null
                                        : Text(
                                            p.secondaryText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                    onTap: () => _pickSuggestion(p),
                                  );
                                },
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
          Material(
            elevation: 6,
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.pin_drop, size: 16, color: Colors.grey),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${_pin.latitude.toStringAsFixed(5)}, ${_pin.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ),
                        if (_looking)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _label,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Branch name (e.g. "Main depot")',
                        prefixIcon: Icon(Icons.store),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _address,
                      minLines: 1,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Address',
                        helperText: 'Auto-filled from the map — edit if needed',
                        prefixIcon: const Icon(Icons.place),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Refresh from map',
                          onPressed: () => _refreshAddress(_pin),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: brandGreen,
                      ),
                      icon: const Icon(Icons.check),
                      label: const Text('Save location'),
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
