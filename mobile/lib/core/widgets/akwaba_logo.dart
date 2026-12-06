import 'package:flutter/material.dart';

import '../theme/akwaba_theme.dart';

class AkwabaLogo extends StatelessWidget {
  const AkwabaLogo({
    super.key,
    this.showTag = true,
    this.compact = false,
  });

  final bool showTag;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final badgeSize = compact ? 30.0 : 36.0;
    final wordmarkStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          fontSize: compact ? 17 : 20,
          color: AkwabaColors.ink,
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: badgeSize,
          height: badgeSize,
          decoration: BoxDecoration(
            color: AkwabaColors.terracotta,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.wb_sunny_rounded,
            color: Colors.white,
            size: compact ? 18 : 21,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              Text('AKWABA', style: wordmarkStyle),
              if (showTag)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AkwabaColors.lagoonSoft,
                    borderRadius: BorderRadius.circular(AkwabaRadii.pill),
                  ),
                  child: const Text(
                    "Côte d'Ivoire & Diaspora",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AkwabaColors.lagoon,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
