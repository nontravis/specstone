<img src="../.github/assets/banner.png" alt="Specstone" width="100%">

[English](../README.md) · **ภาษาไทย**

[![Release](https://img.shields.io/github/v/release/nontravis/specstone)](https://github.com/nontravis/specstone/releases)
[![CI](https://github.com/nontravis/specstone/actions/workflows/ci.yaml/badge.svg?branch=develop)](https://github.com/nontravis/specstone/actions/workflows/ci.yaml)
[![License](https://img.shields.io/github/license/nontravis/specstone)](../LICENSE)

<p align="center"><img src="assets/badge.png" alt="" width="96"></p>

<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/slogan-dark.png">
    <img src="assets/slogan-light.png" alt="Specs carved in stone outlast the code." width="632">
  </picture>
</h1>

Specstone เก็บ PRD และ spec ของโปรเจกต์เป็น markdown ธรรมดาใน git เอกสารจะเปลี่ยนก็ต่อเมื่อเจ้าของอนุมัติ และ AI agent
ทุกตัวที่คุณใช้ทำงานต่อจากเอกสารชุดนี้

<img src="assets/c-dataflow.png" alt="ไอเดียของคุณและ plugin ที่ใช้อยู่ส่งเข้า PRD และ spec ของ Specstone แล้ว agent เครื่องมือวางแผนและเขียนโค้ด และไฟล์ HTML สำหรับแชร์ ดึงข้อมูลออกไปใช้" width="100%">

## ทำไมต้อง Specstone

AI agent เขียนโค้ดได้เร็ว แต่ถ้าแผนอยู่ในหัวคนหรือกระจายอยู่ตามโน้ต agent ก็จะเดา

| ปัญหา | สิ่งที่ Specstone ทำ |
|---|---|
| agent ไม่มีแหล่งเดียวที่บอกว่าต้องสร้างอะไร เลยต้องเดา | PRD ชุดเดียวและ spec ชุดเดียวต่อโปรเจกต์ ในรูปแบบตายตัวที่ agent พึ่งพาได้ |
| agent อ่านไฟล์ทั้งไฟล์ซ้ำๆ เพื่อหากฎข้อเดียว แล้วก็ยังพลาดบางข้อ | `specstone context` ส่งเอกสารของงานนั้นและ section ที่เอกสารลิงก์ถึงให้ agent ใน call เดียว ใน example ไฟล์นี้มีขนาด 14% ถึง 33% ของเอกสารทั้งโปรเจกต์ |
| เอกสารไม่ตรงกับโค้ด และไม่ตรงกันเอง | `specstone check` แสดงทุกจุดที่ขัดกันในรอบเดียว และ skill sync ปรับเอกสารให้ตรงหลังโค้ดเปลี่ยน |
| แต่ละอุตสาหกรรมต้องใช้ spec ต่างกัน | รูปแบบ PRD ใช้ร่วมกันทุกโปรเจกต์ ส่วนรูปแบบ spec มาจาก pack ที่เลือกตามโปรเจกต์ เช่น software, design system, marketing, personal branding หรือ pack ของคุณเอง |
| เอกสารเปลี่ยนแล้วไม่มีใครรู้ | agent เขียนได้แค่ draft และไม่มีอะไรกลายเป็นแผนจนกว่าเจ้าของจะรัน `specstone approve` |

## เริ่มใช้งาน

1. ติดตั้ง CLI บน macOS หรือ Linux (Windows ดู[การติดตั้ง](#ติดตั้ง-อัปเดต-และถอนการติดตั้ง)):

   ```sh
   curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/install.sh | sh
   ```

2. เปิดโฟลเดอร์เปล่าสำหรับโปรเจกต์ (ควรอยู่ใน git เพื่อให้ทุกการเปลี่ยนที่อนุมัติมีประวัติ) แล้วรัน:

   ```sh
   specstone init
   ```

   คำสั่งนี้สร้าง draft ตั้งต้น ไฟล์ตั้งค่าโปรเจกต์ และ skill สำหรับ agent ของคุณ โปรเจกต์เริ่มด้วย pack `prd-core` และ
   `software-tech` ถ้าอยากเริ่มด้วย pack อื่น ให้รัน `specstone init --pack marketing` แทน (`specstone init --list-packs` แสดง
   pack ทั้งหมด) ถ้าจะเปลี่ยนทีหลัง ใช้ `specstone migrate --add <pack>` หรือ `--remove <pack>`

3. เปิด Claude Code ในโฟลเดอร์นั้น (Codex และ Cursor ได้ skill ชุดเดียวกัน) แล้วสั่งว่า:

   > Brainstorm the first feature of my project with the specstone-brainstorming-sdd skill: <ไอเดียของคุณหนึ่งประโยค>

4. อ่าน draft ที่ agent เขียน แล้วอนุมัติ:

   ```sh
   specstone approve
   ```

ตอนนี้คุณมี PRD และ spec ที่อนุมัติแล้ว และงานทุกชิ้นหลังจากนี้เริ่มจากเอกสารชุดนี้

## ทำงานอย่างไร

<img src="assets/b-loop.png" alt="Brainstorm, draft, check, approve, plan, build และ sync วนรอบเอกสาร PRD และ spec" width="100%">

| ขั้น | ใครทำ | ทำอย่างไร |
|---|---|---|
| Brainstorm | agent และเจ้าของ | skill [`specstone-brainstorming-sdd`](../packages/specstone_core/assets/agent/specstone-brainstorming-sdd/SKILL.md) ถามว่าคุณต้องการอะไรและเพราะอะไร |
| Draft | agent | เขียนเอกสารผ่าน `specstone new` และ `specstone set` เท่านั้น ทุกการเขียนจึงถูกตรวจ |
| Check | agent | `specstone check` ต้องไม่เหลือ finding ก่อนส่งให้ตรวจ |
| Approve | เจ้าของ | `specstone approve` แสดง draft ทีละชิ้น ไม่มีอะไรเป็นฉบับจริงจนกว่าจะอนุมัติ |
| Plan | agent | skill [`specstone-plan-sdd`](../packages/specstone_core/assets/agent/specstone-plan-sdd/SKILL.md) วางแผนจากเอกสารที่อนุมัติแล้ว |
| Build | agent | อ่านเอกสารที่งานนั้นต้องใช้ด้วย `specstone context <story> --for implement` |
| Sync | agent | skill [`specstone-sync-sdd`](../packages/specstone_core/assets/agent/specstone-sync-sdd/SKILL.md) ปรับ spec หลังโค้ดเปลี่ยน |

## ตัวอย่าง

ทุกตัวอย่างมาจากการรันจริง agent สวมบทเจ้าของจาก brief หนึ่งหน้า ทำตาม flow ข้างบน แล้วอนุมัติในโหมด `auto` ตัวเลข
เป้าหมายและงบประมาณใน brief เป็นค่าตัวอย่าง และ CI รัน `specstone check` กับทุกตัวอย่าง

| ตัวอย่าง | Pack | แสดงอะไร | agent ได้อะไร |
|---|---|---|---|
| [Todo app](../examples/todo-app/): เว็บแอปที่มี design system ของตัวเอง | `prd-core`, `software-tech`, `software-design-system` | แผนของ story หนึ่งเรื่อง | 17.7 KB จาก 76.2 KB ใน 6 tool call |
| [Personal branding](../examples/personal-branding/): แบรนด์ของ Nonthawit | `prd-core`, `marketing`, `personal-branding` | กฎของ story หนึ่งเรื่อง | 6.4 KB จาก 45.5 KB ใน 4 tool call |
| [Marketing campaign](../examples/marketing-campaign/): แคมเปญเปิดตัว Specstone | `prd-core`, `marketing` | แผนแคมเปญ | 5.0 KB จาก 15.3 KB ใน 6 tool call |

"agent ได้อะไร" คือขนาดไฟล์ที่ `specstone context` ส่งให้ เทียบกับเอกสาร PRD และ spec ทั้งหมดในโปรเจกต์ และจำนวน
tool call ที่ agent ตัวใหม่ใช้จนพร้อมเริ่มงาน โดยนับการโหลด skill ด้วย README ของแต่ละตัวอย่างมี prompt และรายละเอียดเต็ม

## การตั้งค่า

ตั้งค่าใน `.specstone/config.yaml` ยกเว้น environment variable ทุกค่าเป็นทางเลือก เว้นแต่ตารางระบุไว้

| ค่า | ตั้งที่ | ค่าเริ่มต้น | ทำอะไร |
|---|---|---|---|
| `SPECSTONE_APPROVE_MODE` | environment variable | `ask` | `auto` ให้ `specstone approve --auto` อนุมัติ draft ที่ผ่านทุกการทดสอบ clean-draft ส่วน `ask` หรือค่าอื่นใด คำสั่งนั้นจะไม่อนุมัติอะไรและส่งทุก draft ให้คุณ |
| `packs:` | config | ต้องมี `prd-core` | จับคู่แต่ละ pack ที่โปรเจกต์ใช้กับเวอร์ชันที่ปักไว้ในรูป `MAJOR.MINOR.PATCH` pack ที่ไม่ได้ระบุจะไม่ถูกโหลด |
| `code_root:` หรือ `targets:` | config | `code_root: .` | โฟลเดอร์ (เทียบกับ root ของโปรเจกต์) ที่ pointer ของโค้ดใช้เป็นฐาน `targets:` ให้แต่ละ target มี `code_root:` ของตัวเอง ใช้แทน `code_root:` ไม่ใช้คู่กัน |
| `verification_coverage:` | config | ปิด | `fr` (หรือ `true`) หรือ `edge_case` เปิดการตรวจ Verification matrix ต้องมีประเภทเอกสารที่มี section `verification_matrix` |
| `number_label_prefixes:` | config | ไม่มี | prefix เลขป้ายของโปรเจกต์เอง เช่น `[FO-, CO-]` ให้ `check` หาจุดที่อ้างด้วยป้ายแทนลิงก์ |
| `cleanup.*` | config | 24 ชั่วโมง, 256 MB, 7 วัน | `bundles_max_age_hours` และ `bundles_max_mb` จำกัด bundle ที่บันทึกไว้ ส่วน `reports_max_age_days` จำกัด report ที่บันทึกไว้ แต่ละค่าเป็นจำนวนเต็มบวก |
| `check.mermaid_parse_timeout_seconds` | config | `10` | จำนวนวินาทีที่ Node หนึ่งรอบใช้ parse diagram Mermaid ได้ เกินแล้ว `check` รายงาน `diagram_parse_timed_out` ที่ทุก block ที่ยังไม่ได้คำตอบ |

## แนวคิดหลัก

<img src="assets/a-layers.png" alt="คน skill CLI และ core อยู่เหนือเอกสาร PRD และ spec ซึ่ง pack เป็นตัวกำหนดรูปแบบ" width="100%">

- **PRD**: สร้างอะไรและทำไม ได้แก่ vision, goal, feature, user story และ requirement ทุกโปรเจกต์ใช้รูปแบบเดียวกันจาก
  pack `prd-core` ไม่ว่าจะเป็นอุตสาหกรรมไหน
- **Spec**: สร้างอย่างไร ประเภทเอกสารมาจาก pack ที่โปรเจกต์เลือก เช่น tech stack และ API สำหรับ software หรือ
  positioning และ channel สำหรับ marketing
- **Pack**: ชุดประเภทเอกสารที่มีเวอร์ชัน พร้อมกฎของแต่ละประเภท `specstone migrate` ย้ายโปรเจกต์ไป pack เวอร์ชันใหม่โดย
  เก็บประวัติไว้ครบ
- **Pattern**: checklist ที่ pack มีให้สำหรับ feature ประเภทที่พบบ่อย เช่น [`crud`](../packages/specstone_core/packs/software-tech/patterns/crud.yaml), [`auth`](../packages/specstone_core/packs/software-tech/patterns/auth.yaml) หรือ [`payment`](../packages/specstone_core/packs/software-tech/patterns/payment.yaml) ใน
  `software-tech` หรือ [`product_launch`](../packages/specstone_core/packs/marketing/patterns/product_launch.yaml) ใน `marketing` feature ระบุ pattern ที่ใช้ แล้ว story ต้องครอบคลุมทุกข้อ หรือระบุ
  ข้อที่ข้ามไว้ใน out-of-scope ส่วน `check` จะแจ้งถ้าอ้าง pattern หรือข้อที่ไม่มีอยู่จริง ดูรายการได้ด้วย
  `specstone guide --pattern` หรือเปิดดูใน [software-tech](../packages/specstone_core/packs/software-tech/patterns/) และ [marketing](../packages/specstone_core/packs/marketing/patterns/)
- **Draft และ approve**: agent เขียน draft และเจ้าของเป็นคนอนุมัติ เอกสารที่อนุมัติแล้วคือแผน
- **เจ้าของ**: คนที่เป็นเจ้าของเอกสารและอนุมัติทุกการเปลี่ยนแปลง

## Pack และการปรับแต่ง

Pack ที่มากับ Specstone `specstone init` pin `prd-core` และ `software-tech` ให้ `specstone init --pack <pack>` pin pack ที่คุณระบุ
และ `specstone migrate --add <pack>` เพิ่ม pack ทีหลังได้:

| Pack | ใช้กับ |
|---|---|
| [`prd-core`](../packages/specstone_core/packs/prd-core/) | PRD ที่ทุกโปรเจกต์ใช้ร่วมกัน |
| [`software-tech`](../packages/specstone_core/packs/software-tech/) | software: tech stack, architecture, API, security, decision |
| [`software-design-system`](../packages/specstone_core/packs/software-design-system/) | design system ของโปรเจกต์: token, component, guideline |
| [`marketing`](../packages/specstone_core/packs/marketing/) | positioning, audience, messaging, channel, campaign |
| [`personal-branding`](../packages/specstone_core/packs/personal-branding/) | แบรนด์ของบุคคล ต่อยอดจาก `marketing`: story, offer, proof, voice |
| [`agent-skills`](../packages/specstone_core/packs/agent-skills/) | โปรเจกต์ที่สร้าง skill และ agent |

ถ้าอุตสาหกรรมของคุณต้องใช้ประเภทเอกสารที่ไม่มีใน pack ไหนเลย ให้สั่ง agent ใช้ skill [`specstone-customize-doc-types`](../packages/specstone_core/assets/agent/specstone-customize-doc-types/SKILL.md)
โปรเจกต์จะเก็บแค่ส่วนที่เปลี่ยนจาก pack ต้นฉบับ การอัปเกรดจึงยังทำงานได้ pack ส่วนตัวเก็บไว้ที่ `~/.specstone/packs`
ถ้าอยากแชร์ pack หรือส่งให้ ship ไปกับ Specstone ดูหัวข้อ [Packs](../CONTRIBUTING.md#packs) ใน CONTRIBUTING

## ใช้ร่วมกับ agent และ plugin ที่มีอยู่

`specstone init` เขียน skill ชุดเดียวกันให้ Claude Code (`.claude/`), Codex (`.agents/`, `.codex/`) และ Cursor
(`.cursor/`)

| Skill | ใช้ทำอะไร |
|---|---|
| [`specstone-init`](../packages/specstone_core/assets/agent/specstone-init/SKILL.md) | เริ่มโปรเจกต์จากโฟลเดอร์เปล่า |
| [`specstone-brainstorming-sdd`](../packages/specstone_core/assets/agent/specstone-brainstorming-sdd/SKILL.md) | เพิ่มหรือปรับ feature ตั้งแต่ไอเดียจนได้ draft ที่อนุมัติแล้ว |
| [`specstone-update-sdd`](../packages/specstone_core/assets/agent/specstone-update-sdd/SKILL.md) | แก้ค่าหรือข้อความหนึ่งจุดในเอกสารที่มีอยู่ |
| [`specstone-expert-sdd`](../packages/specstone_core/assets/agent/specstone-expert-sdd/SKILL.md) | เขียนหรือยืนยันเอกสารให้ตรงรูปแบบของ template |
| [`specstone-read-sdd`](../packages/specstone_core/assets/agent/specstone-read-sdd/SKILL.md) | ส่งเอกสารที่งานต้องใช้ให้ agent |
| [`specstone-plan-sdd`](../packages/specstone_core/assets/agent/specstone-plan-sdd/SKILL.md) | วางแผนจากเอกสารที่อนุมัติแล้ว |
| [`specstone-sync-sdd`](../packages/specstone_core/assets/agent/specstone-sync-sdd/SKILL.md) | ปรับ spec ให้ตรงหลังโค้ดเปลี่ยน |
| [`specstone-customize-doc-types`](../packages/specstone_core/assets/agent/specstone-customize-doc-types/SKILL.md) | เพิ่มหรือแก้ประเภทเอกสารของโปรเจกต์ |
| [`specstone-bootstrap-prd`](../packages/specstone_core/assets/agent/specstone-bootstrap-prd/SKILL.md) | ปรับเอกสาร PRD ให้ตรงกับ pack เวอร์ชันใหม่ |
| [`specstone-bootstrap-spec`](../packages/specstone_core/assets/agent/specstone-bootstrap-spec/SKILL.md) | ปรับเอกสาร spec ให้ตรงกับ pack เวอร์ชันใหม่ |

Specstone ดูแลแค่ PRD และ spec ไม่ได้มาแทน plugin สำหรับ brainstorm วางแผน หรือเขียนโค้ดที่คุณใช้อยู่ plugin เหล่านั้น
ส่งไอเดียเข้ามาได้ และอ่านเอกสารกลับออกไปด้วย `specstone context`

### Plugin เสริม

Specstone ไม่ต้องใช้ plugin อื่น แต่ plugin ด้านล่างใช้ร่วมกันได้ เพราะทุกตัวเขียนหรืออ่าน markdown ส่งงานที่ plugin
เขียนให้ `specstone-brainstorming-sdd` แล้วให้ plugin อ่านเอกสารที่อนุมัติแล้วกลับไปด้วย `specstone context`

| Plugin | ส่งอะไรเข้ามา | เอาอะไรออกไป |
|---|---|---|
| [superpowers](https://github.com/obra/superpowers) | brainstorm หรือ design doc | plan และโค้ดที่สร้างจาก `specstone context` |
| [BMAD Method](https://github.com/bmad-code-org/bmad-method) | brief, PRD หรือ architecture ที่ agent ของ BMAD เขียน | story ที่ agent ของ BMAD สร้างจากเอกสารที่อนุมัติแล้ว |
| [AI Hero skills](https://github.com/mattpocock/skills) | spec จาก `/grill-with-docs` หรือ `/to-spec` | ticket และโค้ดจาก `/to-tickets` และ `/implement` |
| [Spec Kit](https://github.com/github/spec-kit) | spec ราย feature ที่จะรวมเข้า spec ของโปรเจกต์ | — |
| [Kiro](https://kiro.dev/docs/specs) | `requirements.md` และ `design.md` ที่จะรวมเข้า PRD และ spec | — |

ยังไม่มี plugin ตัวไหนที่ทดสอบร่วมกับ Specstone ครบทั้ง flow ถ้าการส่งต่อตรงไหนพัง เปิด issue ได้เลย

## CLI

พิมพ์ `stn` แทน `specstone` ได้ ถ้าไม่มีเครื่องมืออื่นใน PATH ใช้ชื่อนี้อยู่

| กลุ่ม | คำสั่ง |
|---|---|
| ตั้งค่า | `init`, `migrate`, `upgrade` |
| อ่าน | `context`, `get`, `list`, `search`, `structure`, `refs`, `guide` |
| เขียน (เป็น draft) | `new`, `set`, `rename`, `reorder`, `move`, `delete` |
| อนุมัติ | `approve` |
| ตรวจ | `check` |
| แสดงผล | `format`, `build` |

ดู option ของแต่ละคำสั่งได้ด้วย `specstone <command> --help`

## ติดตั้ง อัปเดต และถอนการติดตั้ง

บน macOS หรือ Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/install.sh | sh
```

บน Windows ใน PowerShell:

```powershell
irm https://raw.githubusercontent.com/nontravis/specstone/main/install.ps1 | iex
```

สคริปต์ติดตั้ง CLI ไว้ที่ `~/.specstone/bin` และเพิ่มโฟลเดอร์นั้นเข้า PATH

อัปเกรดด้วย `specstone upgrade` คำสั่งนี้แทนที่ CLI และถ้าโปรเจกต์ไหนต้องปรับตาม จะพิมพ์คำสั่งที่ใช้ปรับออกมาให้

ถอนการติดตั้ง:

```sh
curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/uninstall.sh | sh
```

```powershell
irm https://raw.githubusercontent.com/nontravis/specstone/main/uninstall.ps1 | iex
```

การถอนการติดตั้งจะเก็บ pack ส่วนตัวใน `~/.specstone/packs` ไว้

## คำถามที่พบบ่อย

**ต่างจาก Spec Kit, Kiro หรือ BMAD อย่างไร?**
[Spec Kit](https://github.com/github/spec-kit) และ [Kiro](https://kiro.dev/docs/specs) เขียน spec ทีละ feature
(requirement, design, task) แล้วพาไปจนเป็นโค้ด [BMAD](https://github.com/bmad-code-org/bmad-method) ใช้ agent หลายบทบาท
เช่น analyst, product manager และ architect เขียน brief, PRD และ architecture ส่วน Specstone เก็บ PRD และ spec ชุดเดียว
สำหรับทั้งโปรเจกต์ ในรูปแบบที่ pack กำหนดตามอุตสาหกรรม ตรวจเอกสารทุกชิ้นเทียบกันเอง และไม่เปลี่ยนอะไรถ้าเจ้าของไม่อนุมัติ

**ใช้ได้แค่กับ software หรือเปล่า?**
ไม่ใช่ รูปแบบ PRD เหมือนกันทุกโปรเจกต์ ตัวอย่างข้างบนมีทั้งแบรนด์บุคคลและแคมเปญการตลาด

**เอกสารเก็บไว้ที่ไหน?**
ใน repository ของคุณเอง เป็น markdown ใต้ `docs/` Specstone เก็บ index ไว้ข้างๆ ในเครื่อง และ git ไม่นับไฟล์นั้น

## สถานะและแผนต่อไป

- [x] ตั้งค่าโปรเจกต์และอัปเกรด pack (`init`, `migrate`, `upgrade`)
- [x] อ่านเอกสารที่งานต้องใช้ (`context`, `get`, `search` และอื่นๆ)
- [x] เขียนเอกสารเป็น draft และอนุมัติ (`new`, `set`, `move`, `approve`)
- [x] ตรวจเอกสารทุกชิ้นเทียบกัน (`check`)
- [x] จัดรูปแบบเอกสารและสร้างไฟล์ HTML สำหรับแชร์ (`format`, `build`)
- [x] skill สำหรับ Claude Code, Codex และ Cursor
- [x] pack สำหรับ software, design system, marketing, personal branding และ agent skill
- [ ] MCP server สำหรับ agent ที่ไม่มี shell

## การมีส่วนร่วมและ license

ดูวิธี build และ test Specstone ใน [CONTRIBUTING.md](../CONTRIBUTING.md) ใช้ license [BSD-3-Clause](../LICENSE)
