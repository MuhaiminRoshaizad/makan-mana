import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// A title, a line of help and maybe one action: for empty, error and
/// permission states. One filled button, the fix; any other way out is plain
/// text under it. Centred unless [align] says start, as beside a wheel on
/// its side.
class StatusMessage extends StatelessWidget {
  const StatusMessage({
    super.key,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    this.otherAction,
    this.onOtherAction,
    this.align = TextAlign.center,
  });

  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  /// A quieter second choice under the first.
  final String? otherAction;
  final VoidCallback? onOtherAction;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    // Large text can make this taller than the room it is given.
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: align == TextAlign.center
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              textAlign: align,
              style: const TextStyle(
                fontSize: 20,
                height: 1.25,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              textAlign: align,
              style: const TextStyle(
                fontSize: 15,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
            if (otherAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              TextButton(onPressed: onOtherAction, child: Text(otherAction!)),
            ],
          ],
        ),
      ),
    );
  }
}
