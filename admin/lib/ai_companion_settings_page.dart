// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ai_admin_repository.dart';
import 'app_theme.dart';

class AiCompanionSettingsPage extends StatefulWidget {
  const AiCompanionSettingsPage({super.key});

  @override
  State<AiCompanionSettingsPage> createState() =>
      _AiCompanionSettingsPageState();
}

class _AiCompanionSettingsPageState extends State<AiCompanionSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _daily = TextEditingController();
  final _monthly = TextEditingController();
  final _perMinute = TextEditingController();
  final _voiceDuration = TextEditingController();
  final _budget = TextEditingController();

  AiAdminDashboard? _dashboard;
  AiCompanionConfig? _config;
  bool _started = false;
  bool _loading = false;
  bool _saving = false;
  bool _testing = false;
  bool _dirty = false;
  String? _error;
  String? _notice;

  bool get _busy => _loading || _saving || _testing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _daily.dispose();
    _monthly.dispose();
    _perMinute.dispose();
    _voiceDuration.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    final repository = context.read<AiAdminRepository?>();
    if (repository == null) {
      setState(
        () => _error = 'Firebase Functions are unavailable in this build.',
      );
      return;
    }
    setState(() {
      _loading = !quiet;
      _error = null;
      if (!quiet) _notice = null;
    });
    try {
      final dashboard = await repository.loadDashboard();
      if (!mounted) return;
      setState(() => _applyDashboard(dashboard));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyDashboard(AiAdminDashboard dashboard) {
    _dashboard = dashboard;
    _config = dashboard.config;
    _daily.text = '${dashboard.config.dailyRequestLimit}';
    _monthly.text = '${dashboard.config.monthlyRequestLimit}';
    _perMinute.text = '${dashboard.config.perMinuteRequestLimit}';
    _voiceDuration.text = '${dashboard.config.maxVoiceDurationSeconds}';
    _budget.text = dashboard.config.monthlyBudgetUsd.toStringAsFixed(2);
    _dirty = false;
  }

  void _changed(AiCompanionConfig config) {
    setState(() {
      _config = config;
      _dirty = true;
      _notice = null;
    });
  }

  Future<void> _save() async {
    final config = _config;
    if (config == null || _busy || !_dirty) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final updated = config.copyWith(
      dailyRequestLimit: int.parse(_daily.text.trim()),
      monthlyRequestLimit: int.parse(_monthly.text.trim()),
      perMinuteRequestLimit: int.parse(_perMinute.text.trim()),
      maxVoiceDurationSeconds: int.parse(_voiceDuration.text.trim()),
      monthlyBudgetUsd: double.parse(_budget.text.trim()),
    );
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final dashboard = await context.read<AiAdminRepository?>()!.saveConfig(
        updated,
      );
      if (!mounted) return;
      setState(() {
        _applyDashboard(dashboard);
        _notice =
            'AI settings saved. Runtime controls now use this configuration.';
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testConnection() async {
    if (_busy || _dashboard?.hasApiKey != true) return;
    setState(() {
      _testing = true;
      _error = null;
      _notice = null;
    });
    String? result;
    try {
      result = await context.read<AiAdminRepository?>()!.testConnection();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
    if (!mounted) return;
    await _load(quiet: true);
    if (!mounted) return;
    setState(() {
      _testing = false;
      if (result != null) _notice = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    final config = _config;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('ai-companion-settings-page'),
        padding: const EdgeInsets.all(20),
        children: [
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: constraints.maxWidth >= 650
                      ? constraints.maxWidth - 150
                      : constraints.maxWidth,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI COMPANION SETTINGS',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Live controls, private configuration, and Gemini operational health.',
                        style: TextStyle(color: AdminColors.muted),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('ai-settings-refresh'),
                  onPressed: _busy ? null : _load,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Refresh'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            _MessageCard(
              key: const Key('ai-settings-error'),
              message: _error!,
              color: AdminColors.coral,
              icon: Icons.error_outline_rounded,
            ),
            const SizedBox(height: 14),
          ],
          if (_notice != null) ...[
            _MessageCard(
              key: const Key('ai-settings-notice'),
              message: _notice!,
              color: AdminColors.green,
              icon: Icons.check_circle_outline_rounded,
            ),
            const SizedBox(height: 14),
          ],
          if (_loading && dashboard == null)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (dashboard == null || config == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('AI settings could not be loaded.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            _ConnectionCard(
              dashboard: dashboard,
              busy: _busy,
              testing: _testing,
              onTest: _testConnection,
            ),
            const SizedBox(height: 16),
            _UsageGrid(dashboard: dashboard),
            const SizedBox(height: 8),
            const Text(
              'Costs are planning estimates from server-side token rates, not live billing data. The budget cap is separate from Google billing controls.',
              style: TextStyle(
                color: AdminColors.muted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _SectionCard(
                    title: 'Availability',
                    subtitle:
                        'Changes are enforced by the backend for new requests.',
                    child: Column(
                      children: [
                        _ConfigSwitch(
                          key: const Key('ai-setting-enabled'),
                          title: 'Global AI companion',
                          subtitle:
                              'Master switch for all RelaxMet AI requests.',
                          value: config.enabled,
                          onChanged: _busy
                              ? null
                              : (value) =>
                                    _changed(config.copyWith(enabled: value)),
                        ),
                        _ConfigSwitch(
                          key: const Key('ai-setting-text'),
                          title: 'Text chat',
                          subtitle: 'Allow authenticated text conversations.',
                          value: config.textChatEnabled,
                          onChanged: _busy
                              ? null
                              : (value) => _changed(
                                  config.copyWith(textChatEnabled: value),
                                ),
                        ),
                        _ConfigSwitch(
                          key: const Key('ai-setting-voice'),
                          title: 'Voice calls',
                          subtitle: 'Allow turn-based speech → Gemini → speech calls.',
                          value: config.voiceCallEnabled,
                          onChanged: _busy
                              ? null
                              : (value) => _changed(
                                  config.copyWith(voiceCallEnabled: value),
                                ),
                        ),
                        _ConfigSwitch(
                          key: const Key('ai-setting-maintenance'),
                          title: 'Maintenance mode',
                          subtitle: 'Temporarily pause AI while retaining every setting.',
                          value: config.maintenanceMode,
                          onChanged: _busy
                              ? null
                              : (value) => _changed(
                                  config.copyWith(maintenanceMode: value),
                                ),
                          color: AdminColors.amber,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Model and limits',
                    subtitle: 'Daily and monthly request limits apply per signed-in user.',
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          key: const Key('ai-setting-model'),
                          isExpanded: true,
                          initialValue:
                              dashboard.supportedModels.contains(config.model)
                              ? config.model
                              : dashboard.supportedModels.firstOrNull,
                          decoration: const InputDecoration(
                            labelText: 'Supported Gemini model',
                            prefixIcon: Icon(Icons.model_training_outlined),
                          ),
                          items: dashboard.supportedModels
                              .map(
                                (model) => DropdownMenuItem(
                                  value: model,
                                  child: Text(
                                    model,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _busy
                              ? null
                              : (value) {
                                  if (value != null) {
                                    _changed(config.copyWith(model: value));
                                  }
                                },
                        ),
                        const SizedBox(height: 14),
                        _ResponsiveFields(
                          children: [
                            _IntegerField(
                              key: const Key('ai-setting-daily-limit'),
                              controller: _daily,
                              label: 'Daily request limit',
                              maximum: 100000,
                              onChanged: _markDirty,
                            ),
                            _IntegerField(
                              key: const Key('ai-setting-monthly-limit'),
                              controller: _monthly,
                              label: 'Monthly request limit',
                              maximum: 1000000,
                              onChanged: _markDirty,
                            ),
                            _IntegerField(
                              key: const Key('ai-setting-minute-limit'),
                              controller: _perMinute,
                              label: 'Requests per minute',
                              maximum: 60,
                              onChanged: _markDirty,
                            ),
                            _IntegerField(
                              key: const Key('ai-setting-voice-duration'),
                              controller: _voiceDuration,
                              label: 'Maximum voice seconds',
                              minimum: 30,
                              maximum: 1800,
                              onChanged: _markDirty,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const Key('ai-setting-budget'),
                          controller: _budget,
                          enabled: !_busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Monthly estimated budget (USD)',
                            helperText: 'Use 0 for no configured budget cap. This is not a provider billing limit.',
                            prefixIcon: Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                          ),
                          onChanged: (_) => _markDirty(),
                          validator: (value) {
                            final parsed = double.tryParse(value?.trim() ?? '');
                            if (parsed == null ||
                                parsed < 0 ||
                                parsed > 1000000) {
                              return 'Enter an amount from 0 to 1,000,000.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Wellness experience',
                    subtitle: 'Recommendations open the existing RelaxMet audio library.',
                    child: _ConfigSwitch(
                      key: const Key('ai-setting-audio-recommendations'),
                      title: 'Audio recommendations',
                      subtitle: 'Offer a relevant RelaxMet soundscape after supportive replies.',
                      value: config.audioRecommendationsEnabled,
                      onChanged: _busy
                          ? null
                          : (value) => _changed(
                              config.copyWith(
                                audioRecommendationsEnabled: value,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const Key('ai-settings-save'),
              onPressed: !_dirty || _busy ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Text(_saving ? 'Saving…' : 'Save AI settings'),
              ),
            ),
            const SizedBox(height: 20),
            _RecentErrors(errors: dashboard.recentErrors),
          ],
        ],
      ),
    );
  }

  void _markDirty() {
    if (_dirty) return;
    setState(() {
      _dirty = true;
      _notice = null;
    });
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({
    required this.dashboard,
    required this.busy,
    required this.testing,
    required this.onTest,
  });

  final AiAdminDashboard dashboard;
  final bool busy;
  final bool testing;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final connected = dashboard.connectionStatus == 'connected';
    final color = !dashboard.hasApiKey
        ? AdminColors.amber
        : connected
        ? AdminColors.green
        : dashboard.connectionStatus == 'error'
        ? AdminColors.coral
        : AdminColors.cyan;
    final status = !dashboard.hasApiKey
        ? 'Setup required'
        : connected
        ? 'Connection verified'
        : dashboard.connectionStatus == 'error'
        ? 'Connection failed'
        : 'Key configured · test required';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  connected ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                  color: color,
                ),
                Text(
                  status,
                  key: const Key('ai-connection-status'),
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                Text(
                  dashboard.config.model,
                  style: const TextStyle(
                    color: AdminColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              dashboard.hasApiKey
                  ? dashboard.connectionMessage.isEmpty
                        ? 'The server has a Gemini secret. Run a real API test before treating AI as available.'
                        : dashboard.connectionMessage
                  : 'GEMINI_API_KEY is missing. In Firebase Functions, configure it with `firebase functions:secrets:set GEMINI_API_KEY`, then deploy. Google sign-in never supplies or activates a Gemini API key.',
              style: const TextStyle(color: AdminColors.muted, height: 1.5),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              key: const Key('ai-test-connection'),
              onPressed: busy || !dashboard.hasApiKey ? null : onTest,
              icon: testing
                  ? const SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_check_rounded),
              label: Text(
                testing ? 'Testing real connection…' : 'Test API Connection',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsageGrid extends StatelessWidget {
  const _UsageGrid({required this.dashboard});

  final AiAdminDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final remaining = dashboard.remainingBudgetUsd;
    final metrics = <(String, String, IconData)>[
      (
        'Total text requests',
        '${dashboard.totalTextRequests}',
        Icons.chat_bubble_outline,
      ),
      (
        'Voice requests',
        '${dashboard.totalVoiceRequests}',
        Icons.mic_none_rounded,
      ),
      (
        'Voice minutes',
        dashboard.totalVoiceMinutes.toStringAsFixed(1),
        Icons.schedule_rounded,
      ),
      (
        'Estimated API cost',
        '\$${dashboard.estimatedCostUsd.toStringAsFixed(4)}',
        Icons.payments_outlined,
      ),
      (
        'Daily usage',
        '${dashboard.dailyRequests} / ${dashboard.config.dailyRequestLimit} per user',
        Icons.today_outlined,
      ),
      (
        'Monthly usage',
        '${dashboard.monthlyRequests} / ${dashboard.config.monthlyRequestLimit} per user',
        Icons.calendar_month_outlined,
      ),
      (
        'Monthly estimated cost',
        '\$${dashboard.monthlyEstimatedCostUsd.toStringAsFixed(4)}',
        Icons.query_stats_rounded,
      ),
      (
        'Remaining configured budget',
        remaining == null
            ? 'Not configured'
            : '\$${remaining.toStringAsFixed(4)}',
        Icons.account_balance_wallet_outlined,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        final width = (constraints.maxWidth - ((columns - 1) * 12)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: metrics
              .map(
                (metric) => SizedBox(
                  width: width,
                  child: _MetricCard(
                    label: metric.$1,
                    value: metric.$2,
                    icon: metric.$3,
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: AdminColors.cyan, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AdminColors.muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: AdminColors.muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _ConfigSwitch extends StatelessWidget {
  const _ConfigSwitch({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.color = AdminColors.cyan,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(height: 1.35)),
      value: value,
      activeThumbColor: color,
      onChanged: onChanged,
    );
  }
}

class _ResponsiveFields extends StatelessWidget {
  const _ResponsiveFields({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 650
            ? (constraints.maxWidth - 14) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: children
              .map((child) => SizedBox(width: width, child: child))
              .toList(),
        );
      },
    );
  }
}

class _IntegerField extends StatelessWidget {
  const _IntegerField({
    super.key,
    required this.controller,
    required this.label,
    required this.maximum,
    required this.onChanged,
    this.minimum = 1,
  });

  final TextEditingController controller;
  final String label;
  final int minimum;
  final int maximum;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => onChanged(),
      validator: (value) {
        final parsed = int.tryParse(value?.trim() ?? '');
        if (parsed == null || parsed < minimum || parsed > maximum) {
          return 'Enter a whole number from $minimum to $maximum.';
        }
        return null;
      },
    );
  }
}

class _RecentErrors extends StatelessWidget {
  const _RecentErrors({required this.errors});

  final List<AiRecentError> errors;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Recent errors',
      subtitle: 'Sanitized operational events only. Message contents and credentials are never shown.',
      child: errors.isEmpty
          ? const Text('No recent AI errors.', key: Key('ai-errors-empty'))
          : Column(
              children: errors
                  .map(
                    (error) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.error_outline,
                        color: AdminColors.coral,
                      ),
                      title: Text(error.code),
                      subtitle: Text(
                        '${error.message}\n${[if (error.model.isNotEmpty) error.model, error.mode, if (error.createdAt != null) error.createdAt!].join(' · ')}',
                      ),
                      isThreeLine: true,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    super.key,
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(height: 1.45)),
            ),
          ],
        ),
      ),
    );
  }
}
