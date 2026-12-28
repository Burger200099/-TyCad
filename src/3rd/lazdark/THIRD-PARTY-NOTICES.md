# Third-party notices

LazDark uses the Free Pascal runtime, Lazarus LCL and Windows system libraries. The controls demo also uses the Lazarus DateTimeCtrls package. Their respective licenses apply. This repository distributes no binaries from those projects.

The following projects informed the implementation. LazDark contains no copied or translated implementation files from either project and has no runtime dependency on them.

- [MetaDarkStyle, revision 7ffcc12](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf) informed the Win32 widgetset integration and control handling. Its Double Commander unit `uwin32widgetsetdark.pas` is copyright © 2021–2024 Alexander Koblov, LGPL 2.1 or later with a linking exception. The MIT-licensed `udarkstyle.pas` is copyright © 2019–2021 Richard Yu and © 2019–2022 Alexander Koblov. LazDark adopts the linking exception used by MetaDarkStyle.
- [win32-darkmodelib, revision e8ec95b](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1) informed the Windows build checks, native theme selection and rendering fallbacks. The project is copyright © 2025–2026 ozone10, MPL 2.0 with MIT-licensed portions, including work from [win32-darkmode](https://github.com/ysc3839/win32-darkmode).

The [GNU Lesser General Public License 2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) in [LICENSE](LICENSE) is reproduced from the Free Pascal 3.2.2 distribution, `rtl/COPYING.txt`.
