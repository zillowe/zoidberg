OpenFX C API headers, vendored for OpenColorIO's OpenFX plugin
==============================================================

Upstream: https://github.com/AcademySoftwareFoundation/openfx
Tag:      OFX_Release_1.5.1 (annotated tag object 43d93ea99255cc61177b0632e421e899e802995e)
Commit:   ab779510b2655b4d11a7e01e5c521f9aa8c88976
Licence:  BSD-3-Clause (LICENSE.md, the repository's; each header carries
          SPDX-License-Identifier: BSD-3-Clause)

OpenFX publishes no sha256/sha512 for its sources (the release's only
digests are for prebuilt binary bundles), and no distribution packages the
headers with a published hash. These files are the tag's own files, as
fetched from raw.githubusercontent.com at the commit above and reviewed
(declarations and macros only; they include nothing but stddef.h,
limits.h and each other). Each file's git blob id matches the one GitHub
publishes for the tag's tree (`git hash-object <file>`):

    8fcd2ea13b5edd8865013ac0b7b91c52728c684f  LICENSE.md
    8de9bc0b343ef1f663d071e57bd568adbfdef727  include/ofxCore.h
    0bb8699e4ad7d6ae513f207c3e94cc3fc2544d54  include/ofxImageEffect.h
    26660a5c945a5a548d7e0c39eddfc70175dca1c7  include/ofxInteract.h
    9ef59dbbbed491616339747c23b538e33a07454c  include/ofxKeySyms.h
    88e3ae8ac8cd3fb1be5ff1e5ee5c8ffd7d39f3ea  include/ofxMemory.h
    ff61a62238e3d6ab0d0e8362d8ea2380f4d3582a  include/ofxMessage.h
    e58fcc41af7cb0eab84030fd6bdd4dd0f01b6d8d  include/ofxMultiThread.h
    1d40143285d7a67192b16b2c914163406581813a  include/ofxOpenGLRender.h
    6e0afb8d5147fcea56d83c36d88808a6dd6668dd  include/ofxParam.h
    f0dfd0ec6e0ae4fb977d34053e25ba5120c8808c  include/ofxParametricParam.h
    4de4f8d61679df6720472be9340e47ec4ac17efc  include/ofxPixels.h
    c28e2818c904887e80222261bd4ac02eec6fc7ea  include/ofxProgress.h
    bc5c55fd7722bd3859df8049cb76b08ce701d047  include/ofxProperty.h
    2920e0db41c045664e88541956a81635a58c69f9  include/ofxTimeLine.h

Only the 14 headers OpenColorIO's plugin (vendor/openfx, with its copy of
the OFX Support library) includes, directly or through each other, are
here. To update: fetch the same paths at the new tag's commit and check
each against the tag's tree (gh api repos/AcademySoftwareFoundation/openfx/git/trees/<commit>?recursive=1).
