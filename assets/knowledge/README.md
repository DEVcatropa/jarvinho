# Security knowledge base

`security.json` holds excerpts of open references. When a question is about information security, the app searches this file on the device and sends the four best excerpts to the AI along with the question, so the answer can teach the steps and name its source.

These texts are **not** under the MIT license of the app. Each source keeps its own:

| Source | Version | License |
|---|---|---|
| [OWASP Cheat Sheet Series](https://cheatsheetseries.owasp.org/) | commit `9b44ea2` | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| [OWASP Top 10:2025](https://owasp.org/Top10/2025/) | commit `3a31f35` | CC BY-SA 4.0 |
| [OWASP Web Security Testing Guide](https://owasp.org/www-project-web-security-testing-guide/) | commit `075d570` | CC BY-SA 4.0 |
| [NIST Cybersecurity Framework 2.0](https://doi.org/10.6028/NIST.CSWP.29) and 25 [NIST SP 800](https://csrc.nist.gov/publications/sp800) guides (listed in `tool/build_knowledge.py`) | downloaded 2026-12-23 | US government work, not subject to copyright in the United States. Attribution: National Institute of Standards and Technology |
| [OWASP API Security Top 10 2023](https://owasp.org/API-Security/editions/2023/en/0x11-t10/) | commit `33cea37` | CC BY-SA 4.0 |
| [MITRE ATT&CK](https://attack.mitre.org/) Enterprise | 20.1 | [MITRE ATT&CK terms of use](https://attack.mitre.org/resources/legal-and-branding/terms-of-use/), see below |
| [Guia do hacker ético](hacker_etico.md) | written for Jarvinho | CC BY-SA 4.0 |
| [LGPD, Lei 13.709/2018](https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/L13709compilado.htm) | compiled text, downloaded 2026-12-23 | Brazilian law, no copyright (Lei 9.610/1998, art. 8, IV). This does not replace the text published in the official gazette |

MITRE ATT&CK license: The MITRE Corporation (MITRE) hereby grants you a non-exclusive, royalty-free license to use ATT&CK® for research, development, and commercial purposes. Any copy you make for such purposes is authorized provided that you reproduce MITRE's copyright designation and this license in any such copy. "© 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation."

Changes made: the texts were split into short sections, and code samples, tables, images and link targets were removed. `security.json` as a whole is shared under CC BY-SA 4.0, except the MITRE ATT&CK excerpts, which keep their own license. OWASP, NIST and MITRE do not endorse Jarvinho.

To add a topic or another language, edit `lib/core/knowledge/glossary.dart`. To update the texts, see `tool/build_knowledge.py`.
