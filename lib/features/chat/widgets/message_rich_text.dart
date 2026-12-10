
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;

import '../../../core/services/external_link_service.dart';
import '../../../config/app_theme.dart';

/// Renders Markdown, spoilers and inline/block LaTeX.
class MessageRichText extends StatelessWidget {
  final String data;

  const MessageRichText({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final parts = _splitMath(data);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final part in parts)
          if (part.isMath)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Math.tex(
                  part.value,
                  mathStyle:
                  part.isBlock ? MathStyle.display : MathStyle.text,
                  textStyle: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                  ),
                  onErrorFallback: (error) => Text(
                    part.value,
                    style: TextStyle(color: AppTheme.error),
                  ),
                ),
              ),
            )
          else if (part.value.trim().isNotEmpty)
            MarkdownBody(
              data: part.value,
              selectable: true,
              inlineSyntaxes: [_SpoilerSyntax()],
              builders: {
                'spoiler': _SpoilerBuilder(),
              },
              onTapLink: (text, href, title) {
                if (href != null) {
                  ExternalLinkService.open(href);
                }
              },
              styleSheet: MarkdownStyleSheet(
                p: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14.5,
                  height: 1.38,
                ),
                h1: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                h2: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                h3: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                code: TextStyle(
                  color: AppTheme.primary,
                  backgroundColor: AppTheme.surface,
                  fontFamily: 'monospace',
                ),
                codeblockDecoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(9),
                ),
                blockquoteDecoration: BoxDecoration(
                  color: AppTheme.surface.withValues(alpha: .7),
                  border: Border(
                    left: BorderSide(
                      color: AppTheme.primary,
                      width: 3,
                    ),
                  ),
                ),
                a: TextStyle(
                  color: AppTheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
      ],
    );
  }

  List<_MathPart> _splitMath(String input) {
    final result = <_MathPart>[];

    final pattern = RegExp(
      r'\$\$(.+?)\$\$|\\\[(.+?)\\\]|\\\((.+?)\\\)|(?<!\$)\$([^$\n]+)\$',
      dotAll: true,
    );

    var cursor = 0;

    for (final match in pattern.allMatches(input)) {
      if (match.start > cursor) {
        result.add(
          _MathPart(input.substring(cursor, match.start), false, false),
        );
      }

      final value = match.group(1) ??
          match.group(2) ??
          match.group(3) ??
          match.group(4) ??
          '';

      final block = match.group(1) != null || match.group(2) != null;

      result.add(_MathPart(value.trim(), true, block));
      cursor = match.end;
    }

    if (cursor < input.length) {
      result.add(_MathPart(input.substring(cursor), false, false));
    }

    if (result.isEmpty) {
      result.add(_MathPart(input, false, false));
    }

    return result;
  }
}

class _MathPart {
  final String value;
  final bool isMath;
  final bool isBlock;

  const _MathPart(this.value, this.isMath, this.isBlock);
}

/// Recognizes ||spoiler text||.
class _SpoilerSyntax extends md.InlineSyntax {
  _SpoilerSyntax() : super(r'\|\|(.+?)\|\|');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(
      md.Element.text('spoiler', match[1]!),
    );
    return true;
  }
}

/// Creates an interactive spoiler widget.
class _SpoilerBuilder extends MarkdownElementBuilder {
  @override
  Widget visitElementAfter(
      md.Element element,
      TextStyle? preferredStyle,
      ) {
    return _Spoiler(
      text: element.textContent,
      style: preferredStyle,
    );
  }
}

class _Spoiler extends StatefulWidget {
  final String text;
  final TextStyle? style;

  const _Spoiler({
    required this.text,
    this.style,
  });

  @override
  State<_Spoiler> createState() => _SpoilerState();
}

class _SpoilerState extends State<_Spoiler> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _revealed = !_revealed;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: 5,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: _revealed
              ? AppTheme.surface
              : AppTheme.textPrimary.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          _revealed ? widget.text : 'Спойлер',
          style: widget.style?.copyWith(
            color: _revealed
                ? AppTheme.textPrimary
                : AppTheme.textPrimary.withValues(alpha: 0.65),
          ) ??
              TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 14,
              ),
        ),
      ),
    );
  }
}
