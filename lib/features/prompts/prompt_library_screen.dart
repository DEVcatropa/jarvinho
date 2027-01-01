import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';
import 'prompt_library.dart';

/// Prompt library: developer and security seed prompts plus the user's own.
/// Tapping one returns its text to the chat input. Security prompts pair
/// with the offline security knowledge base already in the app: sending one
/// loads the matching topics into the answer.
class PromptLibraryScreen extends StatefulWidget {
  const PromptLibraryScreen({super.key, required this.app});
  final AppController app;

  @override
  State<PromptLibraryScreen> createState() => _PromptLibraryScreenState();
}

class _PromptLibraryScreenState extends State<PromptLibraryScreen> {
  late List<SavedPrompt> _mine = widget.app.prompts.loadMine();

  Future<void> _add() async {
    final t = AppLocalizations.of(context);
    final name = TextEditingController();
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.promptAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: InputDecoration(labelText: t.promptName)),
            TextField(
              controller: text,
              decoration: InputDecoration(labelText: t.promptText),
              minLines: 3,
              maxLines: 6,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.promptSave)),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty || text.text.trim().isEmpty) return;
    setState(() => _mine = [..._mine, SavedPrompt(name.text.trim(), text.text, PromptCategory.mine)]);
    await widget.app.prompts.saveMine(_mine);
  }

  Future<void> _delete(SavedPrompt p) async {
    setState(() => _mine = _mine.where((e) => e != p).toList());
    await widget.app.prompts.saveMine(_mine);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    final seeds = seedPrompts(pt);
    Widget section(String title, List<SavedPrompt> prompts) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final p in prompts)
          ListTile(
            leading: Icon(
              p.category == PromptCategory.security ? Icons.shield_outlined : Icons.code_outlined,
            ),
            title: Text(p.name),
            subtitle: Text(p.text.trim(), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: p.seed
                ? null
                : IconButton(
                    tooltip: t.promptDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(p),
                  ),
            onTap: () => Navigator.pop(context, p.text),
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.promptLibrary)),
      floatingActionButton: FloatingActionButton(
        tooltip: t.promptAdd,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: ListView(
        children: [
          section(
            t.promptLibraryDev,
            seeds.where((p) => p.category == PromptCategory.development).toList(),
          ),
          section(
            t.promptLibrarySecurity,
            seeds.where((p) => p.category == PromptCategory.security).toList(),
          ),
          if (_mine.isNotEmpty) section(t.promptLibraryMine, _mine),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.promptLibrarySecurityNote, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
