import re
import sys

# openal-soft's alc.cpp uses std::ranges::for_each(vector | views::transform(member ptr) | views::join).
# current MSVC (VS2022 17.1x) fails to instantiate that (C3889 / C2678 / C2280), and lime's
# native lib can't be rebuilt without it. swap the pipeline for a plain nested loop.
PAT = re.compile(
    r"std::ranges::for_each\(context->mEffectSlotClusters"
    r"\s*\|\s*std::views::transform\(&ContextBase::EffectSlotCluster::operator\*\)"
    r"\s*\|\s*std::views::join,\s*\[\]\(EffectSlotBase\s*&\s*slot\)"
    r"\s*\{\s*slot\.mWetBuffer\.clear\(\);\s*slot\.mWetBuffer\.shrink_to_fit\(\);\s*"
    r"slot\.Wet\.Buffer\s*=\s*\{\};\s*\}\);",
    re.S,
)

REPLACEMENT = (
    "for(auto &cluster : context->mEffectSlotClusters)\n"
    "        {\n"
    "            for(auto &slot : *cluster)\n"
    "            {\n"
    "                slot.mWetBuffer.clear();\n"
    "                slot.mWetBuffer.shrink_to_fit();\n"
    "                slot.Wet.Buffer = {};\n"
    "            }\n"
    "        }"
)


def main():
    path = sys.argv[1]
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        src = f.read()
    if "for(auto &cluster : context->mEffectSlotClusters)" in src:
        print("OPENAL_ALREADY_PATCHED")
        return 0
    out, n = PAT.subn(REPLACEMENT, src)
    if n == 0:
        print("OPENAL_PATTERN_NOT_FOUND")
        return 1
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(out)
    print("OPENAL_PATCHED %d" % n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
