import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import 'guest_account_card.dart';
export 'guest_account_card.dart' show GuestAccountFeature;

class GuestAccountPage extends StatelessWidget {
  const GuestAccountPage({
    this.feature = GuestAccountFeature.profile,
    super.key,
  });

  final GuestAccountFeature feature;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(switch (feature) {
        GuestAccountFeature.profile => 'Profil',
        GuestAccountFeature.ranking => 'Ranking',
        GuestAccountFeature.community => 'Keselamatan komuniti',
      }),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: GuestAccountCard(feature: feature),
            ),
          ),
        ),
      ),
    ),
  );
}
