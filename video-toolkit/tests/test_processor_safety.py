"""
Sécurité des fichiers (#68) : le toolkit ne réécrit jamais la source et n'écrase aucun
fichier qu'il n'a pas produit. FFmpeg et FFprobe sont simulés.
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent))

from src.ffmpeg import ThumbnailResult, TranscodeResult
from src.ffprobe import VideoInfo
from src.processor import VideoProcessor


class FakeProbe:
    def probe(self, path):
        return VideoInfo(
            path=str(path), width=320, height=240, duration=2.0,
            video_codec="h264", audio_codec="aac", video_bitrate=0, audio_bitrate=0,
            fps=25.0, size=Path(path).stat().st_size, container="mp4",
        )


class FakeFFmpeg:
    def transcode(self, input_path, output_path, **kwargs):
        Path(output_path).write_bytes(b"converted")
        return TranscodeResult(input_path=str(input_path), output_path=str(output_path),
                               width=320, height=240, duration=2.0, size=9)

    def thumbnail(self, input_path, output_path, **kwargs):
        Path(output_path).write_bytes(b"poster")
        return ThumbnailResult(input_path=str(input_path), output_path=str(output_path),
                               timestamp="00:00:00", size=6)


def make_processor():
    processor = VideoProcessor(copy_metadata=False)
    processor._ffprobe = FakeProbe()
    processor._ffmpeg = FakeFFmpeg()
    return processor


def make_file(path, content):
    path.write_bytes(content)
    return path


def test_origin_uses_an_mp4_source_as_is(tmp_path):
    source = make_file(tmp_path / "clip.mp4", b"original")
    result = make_processor().process(source, "origin")
    assert result.error == ""
    assert result.variant_path == str(source)
    assert source.read_bytes() == b"original"


def test_origin_never_rewrites_an_uppercase_source(tmp_path):
    source = make_file(tmp_path / "CLIP.MP4", b"original")
    result = make_processor().process(source, "origin")
    assert result.error == ""
    assert source.read_bytes() == b"original"


def test_foreign_file_is_not_overwritten(tmp_path):
    source = make_file(tmp_path / "clip.mov", b"original")
    other = make_file(tmp_path / "clip.mp4", b"my other file")
    result = make_processor().process(source, "origin")
    assert result.error
    assert result.variant_path == ""
    assert other.read_bytes() == b"my other file"


def test_foreign_poster_is_kept_and_not_reported(tmp_path):
    source = make_file(tmp_path / "clip.mov", b"original")
    poster = make_file(tmp_path / "clip_poster.jpg", b"my picture")
    result = make_processor().process(source, "medium")
    assert result.error == ""
    assert result.thumbnail_path == ""
    assert poster.read_bytes() == b"my picture"


def test_output_dir_is_created_and_source_folder_gets_no_video(tmp_path):
    source = make_file(tmp_path / "clip.mov", b"original")
    other = make_file(tmp_path / "clip.mp4", b"my other file")
    out = tmp_path / "work" / "1"
    result = make_processor().process(source, "origin", output_dir=out)
    assert result.error == ""
    assert Path(result.variant_path).parent == out
    assert other.read_bytes() == b"my other file"


def test_new_output_dir_does_not_reuse_a_cached_path(tmp_path):
    source = make_file(tmp_path / "clip.mov", b"original")
    processor = make_processor()
    processor.process(source, "medium", output_dir=tmp_path / "run1")
    result = processor.process(source, "medium", output_dir=tmp_path / "run2")
    assert Path(result.variant_path).exists()
    assert Path(result.thumbnail_path).exists()


def test_own_variant_can_be_rebuilt(tmp_path):
    source = make_file(tmp_path / "clip.mov", b"original")
    processor = make_processor()
    processor.process(source, "medium")
    result = processor.process(source, "medium", force=True)
    assert result.error == ""
