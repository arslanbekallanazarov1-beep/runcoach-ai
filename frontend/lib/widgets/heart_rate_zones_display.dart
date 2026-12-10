import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/elite_theme.dart';

class HeartRateZonesDisplay extends StatelessWidget {
  const HeartRateZonesDisplay({
    required this.zones,
    required this.age,
    this.maxHr,
    super.key,
  });

  final Map<String, Map<String, int>> zones;
  final int? age;
  final int? maxHr;

  static const _zoneColors = <Color>[
    EliteColors.zoneZ1,
    EliteColors.zoneZ2,
    EliteColors.zoneZ3,
    EliteColors.zoneZ4,
    EliteColors.zoneZ5,
  ];

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final entries = zones.entries.toList(growable: false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: EliteColors.backgroundElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    color: EliteColors.statusError,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      strings.heartRateZones,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (maxHr != null || age != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (maxHr != null)
                      Text(
                        '$maxHr BPM',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: EliteColors.stravaOrange,
                                ),
                      ),
                    if (maxHr != null && age != null)
                      Text(
                        ' · ',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    if (age != null)
                      Text(
                        '$age ${strings.years}',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < entries.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Wrap(
                spacing: 8,
                runSpacing: 2,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _zoneColors[i % _zoneColors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          entries[i].key,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${strings.zoneRange} ${entries[i].value['min']}-${entries[i].value['max']} ${strings.bpm}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
