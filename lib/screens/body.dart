import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../model.dart';
import 'settings.dart';
import '../state.dart';
import '../theme.dart';

class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key, required this.state, this.wide = false});

  final AppState state;

  /// Wide screens: details on the left, the estimates on the right, each
  /// filling the height given.
  final bool wide;

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> {
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _cm = TextEditingController();
  final _ft = TextEditingController();
  final _in = TextEditingController();
  final _fat = TextEditingController();
  final _steps = TextEditingController();

  /// The daily burn while it is being typed over.
  final _own = TextEditingController();
  final _ownFocus = FocusNode();
  bool _editing = false;

  AppState get s => widget.state;
  Profile get p => s.profile;

  /// The last profile this screen saved. Any other profile came from outside
  /// (an import), so the fields are refilled.
  Profile? _mine;
  bool? _units;

  @override
  void initState() {
    super.initState();
    _fill();
    s.addListener(_external);
    _ownFocus.addListener(() {
      if (!_ownFocus.hasFocus && _editing) _commitDaily();
    });
  }

  void _external() {
    if (!identical(s.profile, _mine) || s.imperial != _units) _fill();
  }

  @override
  void dispose() {
    s.removeListener(_external);
    for (final c in [_age, _weight, _cm, _ft, _in, _fat, _steps, _own]) {
      c.dispose();
    }
    _ownFocus.dispose();
    super.dispose();
  }

  static String _num(double? v, [int digits = 1]) {
    if (v == null) return '';
    final t = v.toStringAsFixed(digits);
    return t.contains('.') ? t.replaceFirst(RegExp(r'\.?0+$'), '') : t;
  }

  static double? _parse(String t) =>
      double.tryParse(t.trim().replaceAll(',', '.'));

  /// Fills the fields from the profile, in the current units.
  void _fill() {
    _mine = s.profile;
    _units = s.imperial;
    final imp = s.imperial;
    _age.text = p.age?.toString() ?? '';
    _weight.text = _num(
      p.weightKg == null ? null : (imp ? p.weightKg! / kgPerLb : p.weightKg),
    );
    _cm.text = _num(p.heightCm, 0);
    if (p.heightCm != null) {
      final inches = p.heightCm! / cmPerIn;
      var ft = inches ~/ 12;
      var inch = (inches - ft * 12).round();
      if (inch == 12) {
        ft++;
        inch = 0;
      }
      _ft.text = '$ft';
      _in.text = '$inch';
    } else {
      _ft.text = '';
      _in.text = '';
    }
    _fat.text = _num(p.bodyFat);
    _steps.text = '${p.steps}';
  }

  void _save(Profile next) {
    _mine = next;
    s.setProfile(next);
  }

  void _setHeight() {
    double? cm;
    if (s.imperial) {
      final ft = _parse(_ft.text), inch = _parse(_in.text);
      if (ft != null || inch != null) {
        cm = ((ft ?? 0) * 12 + (inch ?? 0)) * cmPerIn;
      }
    } else {
      cm = _parse(_cm.text);
    }
    // Under 50 cm is a half-typed number; leave estimates off until it is done.
    _save(p.copyWith(heightCm: () => cm != null && cm >= 50 ? cm : null));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final imp = s.imperial;
    final body = Body(p);
    // Fits one phone screen; scrolls when space is short (keyboard, large
    // text). The footer sits at the bottom of whatever space is left.
    final inputs = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              'Body',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: cs.onSurface,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.more_vert),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => SettingsPage(state: s)),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _segment<bool>(
              {false: 'Metric', true: 'Imperial'},
              imp,
              s.setImperial,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            // Always tappable. With body fat entered the burn comes from
            // lean mass, so sex isn't needed then, but greying it out
            // looked like the app was stuck.
            child: _segment<bool?>(
              {true: 'Male', false: 'Female'},
              p.male,
              (v) => _save(p.copyWith(male: v)),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: _field(
              _age,
              'Age',
              'years',
              integer: true,
              onChanged: (t) {
                final a = int.tryParse(t);
                _save(p.copyWith(age: () => a != null && a > 0 ? a : null));
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              _weight,
              'Weight',
              imp ? 'lb' : 'kg',
              onChanged: (t) {
                final v = _parse(t);
                _save(
                  p.copyWith(
                    weightKg: () => v == null || (imp ? v * kgPerLb : v) < 20
                        ? null
                        : (imp ? v * kgPerLb : v),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          if (imp) ...[
            Expanded(
              child: _field(
                _ft,
                'Height',
                'ft',
                integer: true,
                onChanged: (_) => _setHeight(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(_in, '', 'in', onChanged: (_) => _setHeight()),
            ),
          ] else
            Expanded(
              child: _field(
                _cm,
                'Height',
                'cm',
                onChanged: (_) => _setHeight(),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              _fat,
              'Body fat %',
              '',
              hint: p.complete
                  ? '~${body.estimatedBodyFat.toStringAsFixed(0)}'
                  : null,
              onChanged: (t) {
                final v = _parse(t);
                _save(
                  p.copyWith(
                    bodyFat: () => v != null && v > 2 && v < 70 ? v : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _field(
        _steps,
        'Steps per day',
        '',
        integer: true,
        onChanged: (t) {
          _save(p.copyWith(steps: int.tryParse(t) ?? 0));
        },
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (name, n) in activityLevels)
            ChoiceChip(
              label: Text(name),
              selected: p.steps == n,
              onSelected: (_) {
                _steps.text = '$n';
                _save(p.copyWith(steps: n));
              },
            ),
        ],
      ),
    ];
    final results = <Widget>[
      const Label('Daily calories burned'),
      if (!p.complete)
        Panel(
          child: Text(
            'Enter age, height, weight, and sex or body fat %',
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
        )
      else ...[
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _daily(body),
              const SizedBox(height: 4),
              if (p.dailyKcal != null) ...[
                _row(
                  'Estimate from your details above',
                  '${thousands(body.calculated)} kcal',
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () => _save(p.copyWith(dailyKcal: () => null)),
                    child: const Text('Use the estimate'),
                  ),
                ),
              ] else ...[
                // Katch-McArdle when body fat is entered: lean mass
                // already carries the difference between the sexes.
                _row(
                  p.bodyFat != null ? 'Resting, from lean mass' : 'Resting',
                  '${thousands(body.resting)} kcal',
                ),
                _row('Daily living', '${thousands(body.living)} kcal'),
                _row(
                  'Walking, ${imp ? (body.walkingKm / 1.609344).toStringAsFixed(1) : body.walkingKm.toStringAsFixed(1)} ${imp ? 'mi' : 'km'}',
                  '${thousands(body.walking)} kcal',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Label('Fat burn while fasting'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_rate(body.fatRateSteady, imp)} per hour',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
                  fontFeatures: tabular,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              if (s.active != null)
                _row(
                  'Right now',
                  '${_rate(body.fatRate(s.hours), imp)} per hour',
                ),
              _row('Per day', mass(body.fatRateSteady * 24, imp)),
              _row(
                'Body fat${p.bodyFat == null ? ', estimated' : ''}',
                '${mass(body.fatKg * 1000, imp)}, ${body.bodyFat.toStringAsFixed(0)}%',
              ),
              _row(
                'Share burned per day',
                '${body.fatSharePerDay.toStringAsFixed(2)}%',
              ),
              _row(
                'TBF loss per day',
                '${body.tbfLossPerDay.toStringAsFixed(2)}%',
              ),
            ],
          ),
        ),
      ],
    ];
    if (widget.wide) {
      // Each half centred in the height; scrolls only if it can't fit.
      Widget pane(List<Widget> c) => Center(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: c,
          ),
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: pane(inputs)),
          const SizedBox(width: 24),
          Expanded(child: pane(results)),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          sliver: SliverList.list(
            children: [...inputs, const SizedBox(height: 32), ...results],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }

  static const _figure = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w500,
    fontFeatures: tabular,
  );

  /// The daily burn. Tap it to type in a figure from elsewhere (a watch,
  /// another app), which then replaces the estimate everywhere.
  Widget _daily(Body body) {
    final cs = Theme.of(context).colorScheme;
    if (_editing) {
      return TextField(
        controller: _own,
        focusNode: _ownFocus,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
        style: _figure.copyWith(color: cs.onSurface),
        decoration: const InputDecoration(
          filled: false,
          isCollapsed: true,
          border: InputBorder.none,
          focusedBorder: InputBorder.none,
          suffixText: 'kcal',
        ),
        onSubmitted: (_) => _ownFocus.unfocus(),
        onTapOutside: (_) => _ownFocus.unfocus(),
      );
    }
    return Semantics(
      button: true,
      label: 'Daily calories burned, ${thousands(body.daily)} kcal. Edit',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          final v = body.daily.round().toString();
          _own.value = TextEditingValue(
            text: v,
            selection: TextSelection(baseOffset: 0, extentOffset: v.length),
          );
          setState(() => _editing = true);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${thousands(body.daily)} kcal',
              style: _figure.copyWith(color: cs.onSurface),
            ),
            const SizedBox(width: 8),
            Icon(Icons.edit_outlined, size: 18, color: cs.outline),
          ],
        ),
      ),
    );
  }

  /// Saves what was typed: a new figure replaces the estimate, an empty
  /// field goes back to it, and the estimate left as it was stays one.
  void _commitDaily() {
    final v = int.tryParse(_own.text);
    final est = Body(p).calculated.round();
    setState(() => _editing = false);
    if (v == null) {
      _save(p.copyWith(dailyKcal: () => null));
    } else if (v >= 500 && !(p.dailyKcal == null && v == est)) {
      _save(p.copyWith(dailyKcal: () => v.toDouble()));
    }
  }

  static String _rate(double g, bool imp) => imp
      ? '${(g / 28.3495).toStringAsFixed(2)} oz'
      : '${g.toStringAsFixed(1)} g';

  Widget _row(String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontFeatures: tabular,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment<T>(
    Map<T, String> options,
    T value,
    ValueChanged<T>? onChanged,
  ) {
    return SegmentedButton<T>(
      showSelectedIcon: false,
      emptySelectionAllowed: true,
      segments: [
        for (final e in options.entries)
          ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {if (options.containsKey(value)) value},
      onSelectionChanged: onChanged == null
          ? null
          : (v) {
              if (v.isNotEmpty) onChanged(v.first);
            },
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    String suffix, {
    bool integer = false,
    String? hint,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.numberWithOptions(decimal: !integer),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(integer ? r'[0-9]' : r'[0-9.,]'),
        ),
        LengthLimitingTextInputFormatter(6),
      ],
      style: const TextStyle(fontFeatures: tabular),
      decoration: InputDecoration(
        labelText: label.isEmpty ? null : label,
        hintText: hint,
        suffixText: suffix.isEmpty ? null : suffix,
      ),
      onChanged: onChanged,
    );
  }
}
