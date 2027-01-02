import 'package:material_ui/material_ui.dart';

import '../../core/security/site_check.dart';
import '../../l10n/app_localizations.dart';

/// What to check: a website [host], or anything else, described by [target].
typedef SecurityCheckRequest = ({String? host, String target});

class SecurityCheckSheet extends StatefulWidget {
  const SecurityCheckSheet({super.key});

  @override
  State<SecurityCheckSheet> createState() => _SecurityCheckSheetState();
}

class _SecurityCheckSheetState extends State<SecurityCheckSheet> {
  final _site = TextEditingController();
  int _kind = 0;
  bool _allowed = false;
  String? _error;

  @override
  void dispose() {
    _site.dispose();
    super.dispose();
  }

  void _start(String target) {
    final host = _kind == 0 ? publicHost(_site.text) : null;
    if (_kind == 0 && host == null) {
      setState(() => _error = AppLocalizations.of(context).checkSiteInvalid);
      return;
    }
    Navigator.pop<SecurityCheckRequest>(context, (host: host, target: target));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final kinds = [t.checkSite, t.checkSystem, t.checkComputer, t.checkPhone];
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.securityCheck, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, name) in kinds.indexed)
                  ChoiceChip(label: Text(name), selected: _kind == i, onSelected: (_) => setState(() => _kind = i)),
              ],
            ),
            const SizedBox(height: 12),
            if (_kind == 0)
              TextField(
                controller: _site,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: t.checkSite,
                  hintText: t.checkSiteHint,
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
            const SizedBox(height: 8),
            Text(_kind == 0 ? t.checkSiteNote : t.checkDeviceNote),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(t.checkPermission),
              value: _allowed,
              onChanged: (v) => setState(() => _allowed = v ?? false),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _allowed ? () => _start(kinds[_kind]) : null, child: Text(t.checkStart)),
          ],
        ),
      ),
    );
  }
}
