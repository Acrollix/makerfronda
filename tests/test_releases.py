from types import SimpleNamespace

import pytest
from PIL import Image

from fronda.rendering import RELEASE_TYPES, CoverRenderer, release_caption
from fronda.template import Rect


def test_caption_rules():
    assert release_caption("Episode", 3) == "Эпизод 3"
    assert release_caption("Film", 3, True) == "Фильм"
    assert release_caption("OVA", 3) == "OVA"
    assert release_caption("Special", 12, True) == "Спешл 12"
    assert release_caption("Custom", 1, False, "  Другая   глава ") == "Другая глава"
    assert release_caption("Custom", 7, True, "Глава {n} из 12") == "Глава 7 из 12"
    assert release_caption("Custom", 2, True, " ") == "Выпуск 2"


@pytest.mark.parametrize("kind", RELEASE_TYPES)
def test_caption_fits_plate(kind):
    renderer = CoverRenderer.__new__(CoverRenderer)
    renderer.profile = SimpleNamespace(episode_plate=Rect(50, 50, 630, 183))
    canvas = Image.new("RGBA", (680, 233))
    label = release_caption(kind, 9999, True, "Я" * 32)
    renderer._draw_episode(canvas, 9999, label.upper())
    left, top, right, bottom = canvas.getbbox()
    assert 50 < left < right < 630
    assert 50 < top < bottom < 183
    assert abs(top + bottom - 233) <= 4
