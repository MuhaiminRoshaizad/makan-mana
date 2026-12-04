import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/place_record.dart';
import 'odds_providers.dart';

/// How lunch at a place was, on its card once anyone has eaten there
/// (docs/decisions.md 028): Good or Not great, and a note for next time.
/// Either can be changed whenever.
class BeenHere extends ConsumerWidget {
  const BeenHere({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlaceRecord? record = ref.watch(
      oddsProvider.select((Map<String, PlaceRecord> m) => m[placeId]),
    );
    if (record == null ||
        (record.visits.isEmpty &&
            record.verdict == null &&
            record.note == null)) {
      return const SizedBox.shrink();
    }
    final OddsNotifier odds = ref.read(oddsProvider.notifier);
    final String? note = record.note;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: const Text(
              'Been here?',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _Answer(
                    label: 'Good',
                    icon: CupertinoIcons.hand_thumbsup,
                    on: record.verdict == Verdict.good,
                    onTap: () => odds.rate(placeId, Verdict.good),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _Answer(
                    label: 'Not great',
                    icon: CupertinoIcons.hand_thumbsdown,
                    on: record.verdict == Verdict.notGreat,
                    onTap: () => odds.rate(placeId, Verdict.notGreat),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (note == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => _editNote(context, ref, null),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.muted,
                  minimumSize: const Size(48, 48),
                ),
                child: const Text('Add a note'),
              ),
            )
          else
            Semantics(
              button: true,
              hint: 'Edit the note',
              child: Material(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppRadii.sm),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _editNote(context, ref, note),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          note,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editNote(
    BuildContext context,
    WidgetRef ref,
    String? note,
  ) async {
    final OddsNotifier odds = ref.read(oddsProvider.notifier);
    final String? saved = await showAppSheet<String>(
      context,
      scrollControlled: true,
      builder: (_) => _NoteSheet(note: note),
    );
    if (saved != null) odds.setNote(placeId, saved);
  }
}

/// Good or Not great: grey when off, ink when on, and the change of
/// colour is animated.
class _Answer extends StatelessWidget {
  const _Answer({
    required this.label,
    required this.icon,
    required this.on,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Duration d = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.short;
    return MergeSemantics(
      child: Semantics(
        toggled: on,
        child: AnimatedContainer(
          duration: d,
          decoration: ShapeDecoration(
            color: on ? AppColors.ink : AppColors.fill,
            shape: const StadiumBorder(),
          ),
          child: TextButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            style: TextButton.styleFrom(
              foregroundColor: on ? AppColors.surface : AppColors.ink,
              minimumSize: const Size(64, 48),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
            ),
            icon: Icon(icon, size: 20),
            label: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}

/// Writes the note. Save hands back the text; closing the sheet keeps the
/// old note.
class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.note});

  final String? note;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final TextEditingController _text = TextEditingController(
    text: widget.note,
  );

  /// Long enough for what to order and what to avoid.
  static const int maxLength = 200;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      // Above the keyboard: the sheet is not in a Scaffold that would make
      // room for it.
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: const Text(
              'Note for next time',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(maxLength),
            ],
            decoration: InputDecoration(
              hintText: 'e.g. Ask for less spicy',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_text.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
