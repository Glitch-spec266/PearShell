# python tests/genius-lyrics.test.py      (no network: only the page parser)
import importlib.util, os
here = os.path.dirname(os.path.abspath(__file__))
for d in ("PearShell", "PearLock"):
    spec = importlib.util.spec_from_file_location("g", os.path.join(here, "..", d, "genius-lyrics.py"))
    g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
    p = g.GeniusLyricsParser()
    p.feed('<p>before</p><div data-lyrics-container="true">one<br>two<div>inner</div>three</div><p>about the song</p>'
           '<div class="Lyrics__Container-x">four</div><div>More on Genius</div>')
    assert p.get_lyrics().split() == ["one", "two", "inner", "three", "four"], p.get_lyrics()
print("ok")
