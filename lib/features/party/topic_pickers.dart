import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../models/category.dart';
import '../../models/impostor_room.dart';
import '../../models/most_likely_room.dart';
import '../lobby/room_form_widgets.dart';

// The topic pickers for The Impostor and Most Likely To..., used by the
// Party Room's game settings.

/// The Word Battle category whose picture shows each topic.
extension TopicPicture on ImpostorTopic {
  Category get picture => switch (this) {
    ImpostorTopic.animals => Category.animal,
    ImpostorTopic.food => Category.food,
    ImpostorTopic.places => Category.place,
    ImpostorTopic.things => Category.thing,
    ImpostorTopic.jobs => Category.person,
    ImpostorTopic.sports => Category.sport,
    ImpostorTopic.movies => Category.cartoon,
  };
}

/// Toggles for the word topics, with the same pictures as Word Battle's
/// categories. At least one stays chosen.
class TopicPicker extends StatelessWidget {
  const TopicPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<ImpostorTopic> selected;
  final ValueChanged<Set<ImpostorTopic>> onChanged;

  void _toggle(ImpostorTopic topic) {
    if (!selected.contains(topic)) {
      onChanged({...selected, topic});
    } else if (selected.length > 1) {
      onChanged({...selected}..remove(topic));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Word topics (${selected.length} of ${ImpostorTopic.values.length})',
          style: AppText.label,
        ),
        Text('Pick your fun! Choose at least 1.', style: AppText.bodySmall),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            // Two across, with wide pictures, like Word Battle.
            final width = (constraints.maxWidth - AppSpacing.xs) / 2;
            return Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.md,
              children: [
                for (final topic in ImpostorTopic.values)
                  SizedBox(
                    width: width,
                    child: CategoryToggle(
                      category: topic.picture,
                      label: topic.label,
                      tapKey: ValueKey('topic-${topic.name}'),
                      selected: selected.contains(topic),
                      onTap: () => _toggle(topic),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Toggles for the question topics, two across. At least one stays
/// chosen.
class QuestionTopicPicker extends StatelessWidget {
  const QuestionTopicPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<MostLikelyTopic> selected;
  final ValueChanged<Set<MostLikelyTopic>> onChanged;

  void _toggle(MostLikelyTopic topic) {
    if (!selected.contains(topic)) {
      onChanged({...selected, topic});
    } else if (selected.length > 1) {
      onChanged({...selected}..remove(topic));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question topics (${selected.length} of '
          '${MostLikelyTopic.values.length})',
          style: AppText.label,
        ),
        Text('Pick your fun! Choose at least 1.', style: AppText.bodySmall),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - AppSpacing.xs) / 2;
            return Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final topic in MostLikelyTopic.values)
                  SizedBox(
                    width: width,
                    child: _TopicToggle(
                      key: ValueKey('topic-${topic.name}'),
                      topic: topic,
                      selected: selected.contains(topic),
                      onTap: () => _toggle(topic),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TopicToggle extends StatelessWidget {
  const _TopicToggle({
    super.key,
    required this.topic,
    required this.selected,
    required this.onTap,
  });

  final MostLikelyTopic topic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      selected: selected,
      label: topic.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.mint : AppColors.background,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.navy : AppColors.outline,
                width: selected ? 3 : 2,
              ),
            ),
            child: Row(
              children: [
                Text(topic.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(topic.label, style: AppText.label)),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.navy,
                    size: 24,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
