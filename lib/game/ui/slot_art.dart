import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../games/slots/slot_machine.dart';
import 'pixel_draw.dart';

/// Símbolos pixel de la tragaperras (24×24), dibujados por código.
abstract final class SlotArt {
  static const double size = 24;

  static const Map<String, Color> _colors = {
    'c': Palette.neonCyan,
    'd': Palette.lanternDark,
    'g': Palette.gold,
    'i': Palette.greyLight,
    'k': Palette.ink,
    'l': Palette.lanternGlow,
    'o': Palette.goldDark,
    'p': Palette.paper,
    'r': Palette.lantern,
    'y': Palette.goldLight,
  };

  static final TextPaint _kanji = PixelFont.title(color: Palette.goldLight);

  /// Dibuja [s] con la esquina superior izquierda en ([x], [y]).
  static void draw(Canvas c, SlotSymbol s, double x, double y) {
    if (s == SlotSymbol.haku) {
      // Sello dorado con el kanji 博 ("juego").
      Px.box(
        c,
        x + 1,
        y + 1,
        22,
        22,
        fill: Palette.goldDark,
        highlight: Palette.gold,
      );
      Px.rect(c, x + 3, y + 3, 18, 18, Palette.lanternDark);
      _kanji.render(c, '博', Vector2(x + 12, y + 12), anchor: Anchor.center);
      return;
    }
    final rows = _bitmaps[s]!;
    final top = y + ((size - rows.length) ~/ 2);
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      var i = 0;
      while (i < row.length) {
        final ch = row[i];
        if (ch == '.') {
          i++;
          continue;
        }
        var j = i + 1;
        while (j < row.length && row[j] == ch) {
          j++;
        }
        Px.rect(c, x + i, top + r, j - i, 1, _colors[ch]!);
        i = j;
      }
    }
  }

  static const Map<SlotSymbol, List<String>> _bitmaps = {
    SlotSymbol.sake: [
      '........................',
      '.........kkkkk..........',
      '.........kpppk..........',
      '..........kpk...........',
      '..........kpk...........',
      '.........kpppk..........',
      '........kppppik.........',
      '.......kpppppiik........',
      '......kppppppiiik.......',
      '......kcccccccccck......',
      '......kcccccccccck......',
      '......kcccccccccck......',
      '.....kppppppppiiiik.....',
      '.....kpppppppppiiik.....',
      '.....kppppppppppiik.....',
      '.....kpppppppppppik.....',
      '.....kppppppppppppk.....',
      '......kpppppppppik......',
      '.......kkkkkkkkkk.......',
      '........................',
    ],
    SlotSymbol.abanico: [
      '........................',
      '........................',
      '..........kkkk..........',
      '.......kkkrrrrkkk.......',
      '.....kkrrrlrrlrrrkk.....',
      '....krrlrrrlrrlrrrlrk...',
      '...krrrlrrrlrrlrrlrrrk..',
      '..krrrrlrrrlrrlrrlrrrrk.',
      '..krrrrrlrrlrrlrrlrrrrk.',
      '...krrrrlrrlrrlrlrrrrk..',
      '....kkrrrlrlrrlrlrrkk...',
      '......kkrrlrlrlrlkk.....',
      '........kkrlllrkk.......',
      '..........kggok.........',
      '..........kgyok.........',
      '..........kgook.........',
      '...........kok..........',
      '...........kgk..........',
      '...........kkk..........',
      '........................',
    ],
    SlotSymbol.farolillo: [
      '...........oo...........',
      '...........oo...........',
      '.........kkkkkk.........',
      '........kggggggk........',
      '.......kkkkkkkkkk.......',
      '......krrrrrrrrrrk......',
      '.....klrrrrrrrrrrrk.....',
      '.....kldddddddddddk.....',
      '....kllrrrrrrrrrrrrk....',
      '....kldddddddddddddk....',
      '....klrrrrrrrrrrrrrk....',
      '....kldddddddddddddk....',
      '....kllrrrrrrrrrrrrk....',
      '.....kldddddddddddk.....',
      '.....klrrrrrrrrrrrk.....',
      '......krrrrrrrrrrk......',
      '.......kkkkkkkkkk.......',
      '........kggggggk........',
      '.........kkkkkk.........',
      '...........oo...........',
    ],
    SlotSymbol.koi: [
      '........................',
      '........................',
      '..........kkk...........',
      '........kkpppk..........',
      '......kkpplllpk.........',
      '....kkpplllllpppk....kk.',
      '...kppllllpppllllpk.kplk',
      '..kpkpllllpplllllllkpllk',
      '..kppplllllllllllllklllk',
      '..kpppllllllpppllllllllk',
      '...kpplllllpppplllkllllk',
      '....kkpppppppplpk..kplk.',
      '......kkkpppppkk....kk..',
      '.........kkkkk..........',
      '........................',
      '........................',
    ],
    SlotSymbol.daruma: [
      '........................',
      '.........kkkkkk.........',
      '.......kkrrrrrrkk.......',
      '......krrrrrrrrrrk......',
      '.....krrlrrrrrrrrrk.....',
      '.....krlkkkkkkkkrrk.....',
      '....krlkppppppppkrrk....',
      '....krkppkpppkppkkrk....',
      '....krkpkkppppkkpkrk....',
      '....krkppppppppppkrk....',
      '....krkpppkkkkpppkrk....',
      '....krrkppppppppkrrk....',
      '....krrrkkkkkkkkrrrk....',
      '....krrrrgggggggrrrk....',
      '....krrrgyrrrrrggrrk....',
      '.....krrrgrrrrrgrrk.....',
      '.....krrrrgggggrrrk.....',
      '......krrrrrrrrrrk......',
      '.......kkkkkkkkkk.......',
      '........................',
    ],
  };
}
