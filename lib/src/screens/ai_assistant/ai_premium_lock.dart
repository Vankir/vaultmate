import 'package:flutter/material.dart';
import 'package:obsi/src/core/subscription/premium_features.dart';
import 'package:obsi/src/screens/settings/settings_controller.dart';
import 'package:obsi/src/screens/subscription/subscription_screen.dart';

/// Shown on the AI tab for free users.
///
/// The tab stays visible on purpose: hiding it would hide the one thing that
/// makes VaultMate different from every other Obsidian task app, and the user
/// would never learn it exists. The assistant itself is Premium — talking to
/// the vault costs real work to build and maintain, while reading and
/// completing tasks stays free.
class AiPremiumLock extends StatelessWidget {
  final SettingsController settingsController;

  const AiPremiumLock({super.key, required this.settingsController});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.auto_awesome, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'The AI assistant is part of Premium',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Ask your tasks questions — "what is overdue this week?", '
              '"move everything from Inbox to today" — and let the assistant '
              'make the changes for you. It uses your own provider key, so '
              'your notes never go through our servers.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ...PremiumFeatures.premiumFeaturesList.map(
              (feature) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check, color: Colors.green, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(feature,
                          style: const TextStyle(fontSize: 14)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubscriptionScreen(
                        settingsController: settingsController,
                      ),
                    ),
                  );
                },
                child: const Text('See Premium'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Reading, adding and completing tasks stays free, forever.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
