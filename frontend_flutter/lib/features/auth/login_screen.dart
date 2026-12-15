import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

/// S-02: login and role-specific registration.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  bool _registering = false;
  bool _busy = false;
  String _role = 'Trainee';
  String _licenseType = 'Private';
  String? _error;

  TextEditingController _controller(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  String _text(String key) => _controller(key).text.trim();

  String? _optional(String key) => _text(key).isEmpty ? null : _text(key);

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String key, {
    required IconData icon,
    bool required = true,
    bool obscure = false,
    TextInputType? keyboard,
    String? Function(String value)? check,
    String? helper,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          key: ValueKey(key),
          controller: _controller(key),
          obscureText: obscure,
          autocorrect: !obscure,
          enableSuggestions: !obscure,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: context.tr(key),
            prefixIcon: Icon(icon),
            helperText: helper,
          ),
          validator: (value) {
            final text = (value ?? '').trim();
            if (text.isEmpty) return required ? context.tr('required') : null;
            return check?.call(text);
          },
        ),
      );

  String? _invalidUnless(bool ok) => ok ? null : context.tr('invalid');

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authProvider.notifier);
    // The password is sent exactly as typed.
    final password = _controller('password').text;
    try {
      if (_registering) {
        await auth.register(RegistrationModel(
          fullName: _text('fullName'),
          email: _text('email'),
          password: password,
          role: _role,
          phone: _optional('phone'),
          licenseType: _licenseType,
          nationalId: _optional('nationalId'),
          licenseNumber: _optional('licenseNumber'),
          experienceYears: int.tryParse(_text('experience')),
          vehiclePlate: _optional('plate'),
          inviteCode: _optional('inviteCode'),
        ));
      } else {
        await auth.login(_text('email'), password);
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _registrationFields() => [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
                value: 'Trainee',
                icon: const Icon(Icons.school_outlined),
                label: Text(context.tr('trainee'))),
            ButtonSegment(
                value: 'Instructor',
                icon: const Icon(Icons.badge_outlined),
                label: Text(context.tr('instructor'))),
          ],
          selected: {_role},
          onSelectionChanged: (value) => setState(() => _role = value.first),
        ),
        const SizedBox(height: 12),
        _field('fullName',
            icon: Icons.person_outline,
            check: (v) => _invalidUnless(v.length >= 3)),
        _field('phone',
            icon: Icons.phone_outlined,
            required: false,
            keyboard: TextInputType.phone,
            check: (v) => _invalidUnless(RegExp(r'^\+?[0-9]{7,15}$').hasMatch(v))),
        if (_role == 'Trainee') ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _licenseType,
              decoration: InputDecoration(labelText: context.tr('licenseType')),
              items: [
                for (final type in const ['Private', 'Public', 'Heavy Truck', 'Motorcycle'])
                  DropdownMenuItem(value: type, child: Text(context.tr(type))),
              ],
              onChanged: (value) => _licenseType = value ?? 'Private',
            ),
          ),
          _field('nationalId',
              icon: Icons.credit_card,
              required: false,
              keyboard: TextInputType.number,
              check: (v) => _invalidUnless(RegExp(r'^[0-9]{6,20}$').hasMatch(v))),
        ] else ...[
          _field('licenseNumber',
              icon: Icons.badge_outlined, check: (v) => _invalidUnless(v.length >= 3)),
          _field('experience',
              icon: Icons.timelapse,
              keyboard: TextInputType.number,
              check: (v) => _invalidUnless((int.tryParse(v) ?? -1) >= 0)),
          _field('plate', icon: Icons.directions_car_outlined, required: false),
          _field('inviteCode', icon: Icons.key_outlined, obscure: true),
        ],
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(context.tr('appName')),
          actions: const [SettingsActions(showLogout: false)],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_registering) ..._registrationFields(),
                      _field('email',
                          icon: Icons.mail_outline,
                          keyboard: TextInputType.emailAddress,
                          check: (v) => _invalidUnless(
                              RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v))),
                      _field('password',
                          icon: Icons.lock_outline,
                          obscure: true,
                          helper: _registering ? context.tr('passwordRule') : null,
                          check: _registering
                              ? (v) => _invalidUnless(v.length >= 6)
                              : null),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error!,
                              style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        ),
                      FilledButton.icon(
                        onPressed: _busy ? null : _submit,
                        icon: Icon(_registering ? Icons.person_add_alt : Icons.login),
                        label: Text(context.tr(_registering ? 'register' : 'signIn')),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _registering = !_registering;
                                  _error = null;
                                }),
                        child: Text(context.tr(_registering ? 'signIn' : 'register')),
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
