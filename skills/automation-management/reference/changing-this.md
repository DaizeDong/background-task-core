# 改这个仓之前先读这个

这份文档给**下一个要改这个仓的人或 agent**。它不列路由、不列模块、不列能力,
那种清单会漂,而漂了之后它和一份准确的清单长得一模一样。这里只放两样东西:
**不能破的不变量**,和**这个仓已经踩过的坑**。前者是设计决定,后者是事故记录,
两样都不会因为有人加了一个面板就过期。

要找清单:设置和它们的环境变量在仓根 `config.schema.json`(`CONFIG.md` 由它生成),模块分工在 `scripts/background_task_core/` 各模块开头的文档字符串,路由在 `server.py` 里按 path 顺序读。

---

## 一 · 这个仓在对抗什么

一句话:**它存在的理由是「坏了但看起来没坏」这一类失败。**

如果改动之后某个东西坏掉时页面仍然显示正常,那个改动就是失败的,哪怕功能上它工作。
反过来,一个功能不全但把「我没查」说清楚的面板,是合格的。

这一类失败有三种常见形状,**它们会在这个仓的任何一层复发**:

**「未检查」和「零」长得一样。** 一个没配路径的来源渲染成 0,和一个真的是 0 的来源
渲染成 0,读的人无从分辨。所有面板都必须把「有没有查成」和「查出了什么」分开报。

**看着可点却不可点。** 一个能聚焦、能按下、按下去有成功提示、而实际什么都没变的控件。
这个仓里最近的一例:页面上能排链的顺序并保存,但一个环境变量压着它, 所以页面必须
主动说出「你改的当前不生效」,而不是报告一次成功。

**两份东西漂了。** 同一个事实写在两个地方,改了一处。漂了之后两份都还在正常渲染,
看不出哪份是对的。

---

## 二 · 不变量

改动时这些不能破。每一条后面是它的来历,不是空话。

### 缺失、零、坏掉,必须是三种不同的显示

不是两种。「我没查」「我查了是零」「我查了但出错了」要采取的行动完全不同,
所以它们不能共用一个画面。这条在代码里的体现遍布各处:`cheap_share` 在没有样本时
是 `None` 而不是 `0`;账本文件不存在时页面写「未检查」而不是画一排 0;
产物新鲜度有五个状态而不是两个。

**一个字段有默认值的时候尤其危险**, 默认值会把「没设」变成一个看起来正常的值。

### 汇总层只搬结论,不重新判定

任务用它自己的判定键,产物用 freshness 的状态,仓库用 repos 的状态。
在汇总层另立一套「怎么算失败」等于把同一条规则写两遍,而两份规则漂了的时候,
两块内容都还在正常渲染。

汇总视图的验收判据是**逐来源对数**:总条数必须等于各来源自己报的条数之和,
并且逐来源分别对齐。「渲染出来了」不是验收。

### 能变成一份的就变成一份

先想能不能删掉第二份(让它派生出来),再想能不能生成它。不要靠加对账检查来维持两份。

### 写方硬失败,读方可降级

读不到东西就干净地报「未初始化」并说清该配什么;写不进去必须抛,不许耸肩。
一个把真实观察扔掉的写方、或者「好心」退回别处写的写方,都是 bug。

### 公开仓里不许出现机主的私有标识

这是个公开仓。仓名、家目录下的约定路径、真实数据,一个都不能进。
`.pii-allow` 不是出口, 那个文件顶上写着机主自己的数据一条都不许加进去。

**判据是动态的**:同一段文字,在一个私有仓被创建并登记之后才成为泄漏。
所以问的不是「这串字符看着敏不敏感」,而是「它此刻指不指得到一个真实存在的私有东西」。

### 这个模块的对外返回都要能过 `json.dumps`

读侧模块的每个返回最终都进 HTTP 响应。

---

## 三 · 前端的坑

前端没有构建步骤:`console.html` 是外壳,脚本是 `static/` 下由 `static/app.js` 按序载入的
一组经典脚本,共享一个全局作用域。它的坑有一个共同点:
**看不出来,只能量出来。**

脚本可以并行下载,执行仍按依赖顺序。静态资源用内容 ETag 重新验证;带令牌的 HTML 和 API 响应保持 `no-store`。
工作台与工作记录只绘制当前页,返回已读页面时从现有数据重画。运行详情中的历史与分类图表展开时才绘制,不要把隐藏图表重新挂回每次筛选的渲染路径。
技能和插件分别读取 `/api/skills`、`/api/plugins`,先完成的先显示;组件目录由 `loadComponents` 独立读取。修改资源后两路都要刷新。
来源明确回 `available:false, unchecked:true` 时表示未配置;读取失败仍是失败,不能仅凭 `available:false` 把它算成未检查。

顶栏和内容共用 `--workspace-gutter`。窄屏标签保持单行横向滚动,刷新状态留在旁边;切页时只调整导航条的横向位置,不要用会连带移动整页的 `scrollIntoView()`。
工作台的日期对齐按列表容器宽度决定,不能按整扇窗口判断:两列并排时,每张列表的可用宽度只有一半。

### 量 computed style,不要靠看

一次真实事故:明细表每行从 20px 变成 184px、整张表 9300px 高,
原因是行上写了 `class="row"`,撞上 Tabler 自己的栅格类 `.row{display:flex}`,
于是每个 `<tr>` 变成 flex 容器、九列竖着堆起来。**页面不报任何错,字一个不少,
只是排成了九行。** 真浏览器里量 `getComputedStyle(tr).display` 才看得出来。

Tabler 的布局类不要用在 `<table>/<tr>/<td>/<th>` 上。

### 两个 document 级 click 监听,先注册的先跑

`stopPropagation` 拦不住同一个元素上的另一个监听(那要 `stopImmediatePropagation`)。
新加的挂点如果和已有的 `[data-task]` / `[data-goto]` 这类选择器有重叠,
**必须放进先注册的那个监听里**,否则点击会被另一条接走, 实测表现是
「动作确实执行了,但人被弹到了另一屏」,看起来像按钮点错了地方。

### 能聚焦就必须能激活

给一个元素加 `tabindex="0"` 而不把它接进 Enter/空格处理器,
造出的是一个能用 Tab 停上去、按回车没反应的控件。那比根本停不上去更糟,
因为它**看起来**是可操作的。

### Esc 只退一层,新的展开态要登记

页面没有快捷键。Esc 的分派在 `navigation.js` 的 `handleEscape`:对话框、弹出层和下拉菜单开着时不动,
焦点在能打字的框里时先清空再离开,其余按当前分区查 `ESC_STEPS`。新加一种「展开着、可以收起」的状态时,
在那张表里给它所在的分区加一步,并让那一步只在状态真的开着时返回 true;
不在表里的分区什么都不做,这样 Esc 不会去改一屏看不见的东西。逻辑放在 `navigation.js` 而不是 `events.js`,
是为了让按键约定集中在一处。

这一屏没有可退的层时,Esc 的最后一步是 `returnToOrigin()`:只有下钻来的屏才有来源,回去一次就用掉。
「下钻」由 `navigation.js` 的 `DRILL_TARGETS` 认(`data-task`、`data-goto` 等),`events.js` 在点击的捕获阶段调 `markDrill()`。
新加一种「跳到别的屏去看细节」的按钮,把它的属性加进 `DRILL_TARGETS`,否则目的屏不会有「← 返回」。
从侧栏进来要传 `showView(key, true, {reset:true})`,那样到达的屏没有来源。

地址里 `/` 后面那段只放行给会话屏和仓库屏。仓库屏由 `repositories.js` 的 `repoRoute(arg)` 接:选中的仓写进 `#repos/<仓名>`,
人点的选中用 `pushState` 加一条历史(浏览器后退回到上一个仓),自动选中和「原来那个仓不见了」用 `replaceState`;
同一屏里换仓不把人送回页顶。新的屏要带参数,照这个样子给它一个 route 函数,再在 `showView` 里放行它的 arg。

### 外框:一个刷新、标签上的徽章

顶栏的刷新会把 `PAGE_READS[当前屏]` 全部重跑一遍,所以卡片上不要再加一个同样的刷新图标;
新面板的读取挂进 `PAGE_READS` 就有了刷新。只有比整页刷新便宜得多、而且只读一小块的,才单独给一个带字的按钮
(会话库的「重新扫描」是唯一的例子)。徽章用 `setBadge(视图, 数, 是否只是警告, 说明)`,
来源路径登记在 `BADGE_SOURCES`,页面读完后补读的便宜来源登记在 `BADGE_LOADERS`:「…」和「?」是靠这两张表和 `api()` 报上来的读取记录判断的。
从没请求过的来源不画徽章;贵的来源(仓库扫描、计划任务)不进 `BADGE_LOADERS`,它们的徽章等那一屏打开时才有。

刷新按屏记(`PAGE_REFRESHING_VIEWS`):一屏在读,别的屏照样能刷新。读完的清点由 `readPage` 做,第一次进屏和点刷新是同一份:它只数这一屏的读取函数**同步**发出的那几路 `api()`(`API_READ_COLLECTORS`),所以新的读取函数要在第一个 `await` 之前调 `api()`,否则它读坏了顶栏看不见。后端对没配的来源回 200 加 `available:false` 的,把路径登记进 `api.js` 的 `API_UNCHECKED_WHEN_UNAVAILABLE`,徽章和顶栏就会把它算成「未检查」(淡色虚线框里的一横)而不是「?」;没登记的 `available:false`(比如工作记录的 `work_reader_failed`)照旧算读取失败。徽章记在能处理那件事的那一屏上:记忆索引在「客户端技能与记忆」,所以它的来源登记在 `BADGE_SOURCES.resources`,不在存储清理上。

### 对话框、确认框和菜单

对话框一律用 `console-dialog` 外壳(`.dialog-head` 里标题加 ✕,`.dialog-body`,`.dialog-foot` 里次要按钮在前、主按钮在后),
标记上写 `closedby="any"`。点遮罩只交给浏览器的 `closedby`,不要写 `event.target===dialog` 的点击处理:
那种写法在输入框里拖选文字、松手落在遮罩上时也会关掉对话框。忙着和有人打了字的时候调 `actions.js` 的
`syncDialogDismiss(dialog, busy, dirty)`,它把 closedby 改成 none / closerequest,并让 ✕ 跟着取消一起灰掉。
有输入框的对话框包进 `<form method="dialog">`,主按钮 `type="submit"`,其余按钮一律写 `type="button"`:
表单里没写 type 的按钮默认是提交,排在前面的「取消」就成了 Enter 按到的那一个。提交处理先 `preventDefault()`,
再调原来的函数,函数开头照样核一遍条件。✕ 写 `data-dismiss="<取消按钮 id>"`,点它就是点那个取消。

要问一句「确定吗」用 `askConfirm({title, body, items, more, confirmLabel, danger})`,它返回 Promise<boolean>,
取消、Esc、点遮罩都是 false;危险的确认把焦点放在取消上。不要再用浏览器自带的 `confirm()` / `alert()`。结果要留给人核对的,写进页面上的状态行。

行内的「更多」菜单用 popover:按钮写 `popovertarget`,菜单写 `popover` 和 `.pop-menu`,位置由 CSS 的
`position-area` 贴在按钮下方。菜单的开合用 toggle 事件(捕获阶段)记下来,列表重画之后再 `showPopover()`;
菜单里的项被选中后先 `closeMenuFor(el)`,接下来弹出的对话框关掉时焦点才回得到「…」上。

### 不可用的按钮:一条样式,一个函数

按钮灰掉的样式只有 `styles.css` 末尾那一条 `button:disabled`,带 `!important`:变体规则(主按钮、危险按钮、
行内操作列、对话框提交)个个比它具体,以前就是它们把灰掉的按钮染回能点的样子。新写带颜色的变体或悬停规则时,
加上 `:not(:disabled)`。

灰掉一个按钮走 `api.js` 的 `setDisabled(button, reason)`(页面自己的原因走 `ConsoleActions.gate`,只读预览会压过它),
拼 HTML 时用 `disabledTitle(label, reason)` 或 `ibtn(sym, label, extra, cls, reason, hint)`。
提示一律是「动作名（不可用：原因）」,动作名只取一次(aria-label、`.control-label`、原 title 依次),重复同步不会叠后缀;
带字的按钮在标记里写 `data-label`,因为它的 title 会随状态变。只读不写的 POST(比如看 git status)给 `api()` 传 `inspect:true`,
它就不进「最近操作」、不锁全页。清除筛选按钮的亮灭由 `operations.js` 的 `syncResetFilters()` 统一算,
新加一个筛选范围时在 `RESET_FILTER_COUNTS` 和 `RESET_FILTER_SEARCH` 里各加一行。

### 四种状态、时间、数字、提示条:用 api.js 里的那一份

读取中、未检查、零、读取失败必须是四种样子。拼 HTML 时用 `loadingBlock(what)`、`emptyBlock(text,{filtered:'<筛选范围>'})`、
`errorBlock(what, error, retryAttr)` 和 `countCell(state, n, reason)`(state 取 loading / unchecked / broken / ok),
筛选计数用 `matchCount(n, m, unit)`。`errorBlock` 只把人话放进正文,`work_reader_failed` 这种代号和「说明 (代号)」里的括号只进 title。
时间用 `fmtTime(ts,{relative, now, soon})`,要悬停全称就用 `timeTag(ts)`;数字用 `fmtNum(n)`,字节用 `kb(n)`。

`toast(message, tone)` 的 tone 是 ok / info / warn / bad,不写就是 info。成功(读回来确认过的)写 'ok',
只是受理、还没确认的写 'info' 或 'warn',出错写 'bad'(它会一直留着)。操作面板的收起和 ✕ 在 `ConsoleActions`
(`collapseDelay`、`dismiss()`、`expand()`)。

字号只有 `--fs-title` / `--fs-lead` / `--fs-body` / `--fs-meta` 四档(20/14/13/12),`--fs-chip` 只是 `--fs-meta` 的别名,
别再写死 px。新表头、新芯片加进 `workbench.css` 末尾那两条共用规则的选择器里,只在自己的规则里写颜色和描边。

### 「落在那一片」不是判据,判据得是一个等号

跳转/定位/对齐类的验证,必须写成「期望位置 == 实际位置」的等号,
不能写成「看起来落在那附近」。一次真实事故:点连续降级段跳到明细,
落点一直稳定地差几条,而段内每条记录长得都一样,所以目视完全看不出来。

---

## 四 · 后端的坑

### 两套编号并存时,名字必须各自说清自己是哪一套

账本里有「绝对物理行号」(含空行和坏行)和「列表下标」两套编号。
一个叫 `index` 的字段在这种场合说不清自己是什么, 现在它们分别叫 `_i` / `start_i`
和 `start_offset`。两个数在一个没有空行的账本上恰好相等,
所以在干净数据上永远发现不了这件事。

### 缓存键要跟着文件走,不要按时间过期

账本是只追加的,缓存键是 (路径, 字节数, mtime)。写成「缓存 N 秒」会让
一次刚发生的调用在页面上消失几秒,而「跑完了但看不见」正是这个仓要防的形态。

### 判据挑错字段,和没查一模一样

一次调查里拿 `provider` 字段去找合成名字,得到 0 条,差点据此宣布干净,
那些记录的 `provider` 是 `null`,合成名字藏在 `chain` 字段里。
结论至少换一个判据复核一次。

**同一形状还有一次更贵的**:代码注释里写着「2026-09-08 核实,**没有任何计划任务在跑
摄入器**」,而核实方法是按名字去任务计划里找。真相是摄入有两条路径,高频那条是被
**另一个任务在内部调用**的, 按名字永远查不到。于是一条「我核实过,没有」的注释,
比它替换掉的那句错得更有底气,而且那句话还经 `/api` 下发到了页面上。
**一个关于机器配置的断言,从这个仓里说出去就成了对外契约的一部分,而这个仓看不见那台机器。**
现在那两处只写形状不写排班,要知道摄入新不新鲜看 `ingest_verdict`(它读数据自己的时间)。

---

## 五 · 反复出现的那几个

这些在这个仓里**各出现过三次以上**。复发说明它们不是手滑,是某种直觉在反复产生同一个错误。

### `except OSError: continue`(复发四次)

吞掉一个读不到的条目然后继续,于是「这个目录里没有东西」和「有东西但我读不了」
变成同一个空列表。**读不到要计数并报出来**,哪怕只是一个 `errors` 字段。

### 一份规则两三份实现(复发六次)

调色板、返回码集合、PowerShell 解析器、参数闸……每一次都是「这里再写一遍更方便」。
处理顺序见前面那条不变量:先想能不能让第二份派生出来。

### 「我核实过,没有」而核实方法有盲区

按名字去找一个被别人内部调用的东西,永远找不到。
**一个带着核实日期的否定结论,比没有结论更容易被信。**

### 一个防 X 的判据,把 X 钉成了期望值

事件日志读完时会抛 259,而判据写的是 `"259" in str(e)`, 子串匹配,
于是一个消息里含 `record 12590` 的无关错误被判成「正常读完」,
结果是 `enabled=True`、`dropped=0`、条数偏小但看起来确定。
**那正是这个模块开头写着要防的那件事。**(2026-09-15 已收紧为词边界匹配。)

---

## 六 · 依赖边界与不同约定

### 同一个威胁,两个模块给出相反结论

对「一个联接指向树外」这件事:一处专门写了用例挡它,另一处**刻意不解析最后一段**、
明确放弃这道防护,因为那边的东西就是用目录联接部署的,解析掉会把合法路径判成越界。

两处都诚实,理由都写在各自的代码旁边。**但这是一个仓里的两套标准**,
而放弃防护的那一侧没有任何用例记录「真遇到会怎样」。
要动任何一侧之前,先读另一侧的理由。

### 默认值跟随依赖

模型调用页从已安装的 `llmcall.DEFAULT_CHAIN` 读取默认顺序，账本里的链只说明那次调用实际采用的顺序。不要把历史观察或控制台里的一份常量当成当前配置。

---

## 七 · 加一个新面板要动哪些地方

按顺序。标星的是**漏了不会报错**的。

0. Keep task authority in the core and optional capabilities in their component providers. Simplifying internals must preserve the existing controls, content and exports unless the user explicitly retires them.
1. Register component reads in `integrations.ADAPTERS`; parameterized reads and component actions belong in `component_routes.py`. Load optional providers on request. Library dependencies (`llmcall`, `fleet_guards`, `convo_chain`) supply rules; observed producers supply their CLI or snapshot data.
2. `server.py`:GET 路由、必要时 POST 路由与它的 `Refused` 处理。
   **每条 `/api/` 分支都要 `_authed()`**。
3. 前端是模块化的,不再是一个 `console.html` 里的大脚本:
   `static/panels/<name>.js` 一个文件,登记进 `static/app.js` 的 `CONSOLE_MODULES`
   (顺序即依赖顺序,`events.js` 永远最后),新样式表单开一个 `static/<name>.css`
   并在 `console.html` 里 `<link>`。服务端下发的静态文件集合由 `static/` 目录本身得出,不用另外登记。
   已有页面区的样式不再往共用表里加:每个页面区有自己的 `static/page-<区>.css`
   (automation / diagnostics / work),选择器限定在本区的 section 里,
   覆盖共用规则也在那里写。某一屏自己的元素挂点同理,放在它的面板文件里的 `start<Name>()`
   (如 `startTasksPage`、`startDiagnostics`),`events.js` 只在原位置调用它,
   自己只留下两个 document 级点击监听里依赖先后顺序的分支。分区的名字在
   `static/navigation.js` 的 `VIEW_GROUPS`,首次读取挂在 `static/operations.js` 的 `PAGE_READS`。
   要标成 `OPTIONAL_PANELS` 的面板有三条硬要求:载入时不碰 DOM(只定义全局,挂点放进
   一个 `start<Name>()`,由 `events.js` 用 `typeof` 守卫调用);它的容器写死在静态 HTML 里,
   载入失败时 `app.js` 才有地方写「加载失败」;所有异步路径自己 catch,
   漏出去的 rejection 会点亮整页的「Console module failed」。别的模块调用它时一律 `typeof` 守卫。
4. ★ 侧栏徽章:`setBadge()`,外加 `BADGE_SOURCES` / `BADGE_LOADERS` 两张表(见上面「外框」那一节)。
   不加的话这一屏「有事」时没人知道,而页面看起来很正常。
5. ★ 总清单 `attentionRows()`(在 `panels/overview.js`)里的对应项,如果这一屏会产出「要人管的事」。
   诊断屏的 `renderTodo()`、诊断屏的格子和工作台摘要用的 `attentionSummary()` 都读这一份;新的一类还要在
   `ATTENTION_SOURCES` 里登记它读哪条 `/api/` 路径,否则摘要分不出它是「读取中」还是「零条」;
   再在 `workbench.js` 的 `ATTENTION_KINDS` 里给它一行(名字、诊断筛选值、芯片文字),
   否则工作台顶上那条「要处理」不会出现这一类,而且不报错。
   「读取中 / 读取失败 / 没在查」由 `readState()` 一处判定,三处都调它,别在调用方再各判一次。
6. ★ 新读的环境变量要进同目录 `configuration.md` 的表,每一行都必须写明「不设会怎样」。
7. ★ 真浏览器跑一遍:量 `scrollHeight`、量关键元素的 `getComputedStyle`、
   窄窗口(约 400px)量有没有横向溢出。

带 ★ 的那几步,漏了不会有任何东西变红。

---

## 八 · 看起来能改、其实不该改

- **不要恢复「不用框架」。** 外壳是 vendored 的 Tabler,随仓发、不吊 CDN,
  这台控制台正是出事的时候要打开的,而出事的时候网络是最不该依赖的东西。
- **不要给这个仓加 `ARCHITECTURE.md` / `CONTRIBUTING.md`。**
  它们没有可对账的内容,落地就是几份会漂的散文。这份文档刻意只写不变量和事故,
  就是为了不变成那样。
- **不要在业务代码里留「`fleet_guards` 导入失败就退回一份本地拷贝」的 fallback。**
  实测过:一份陈旧拷贝在路径没改全的地方会赢过当前那份。导入失败就硬失败,
  报错给出 `pip install -e "$(git config --get fleet.guards)"`。
- **不要把「某一列在真实数据上是空的」当成这个字段没用。** 有些字段的价值只在
  下一次异常发生时兑现,而那种时候没有别的东西会说话。
- **动作表的路径闸里,`abspath` 不是 `realpath` 的笔误,末尾那一段也是刻意不解析的。**
  这台机器用目录联接部署,解析掉会让合法路径被判成越界。代价写在那段代码的 docstring 里,
  要改先读它。
- **`Refused` 带 `code` 不是为了好看。** 一个动作上有好几道闸互相兜底,
  只说「拒绝了」分不出是哪一道拦的, 放开其中一道,另一道仍然会挡。
  `code` 让调用方和页面知道是哪一道。
- **「有两份实现」不一定是错的,先读注释。** 这个仓里有几处刻意的重复,
  比如对外契约那一份带着 `authority` 字段自述它是谁;还有几处刻意**不合并**的两分
  (missing 与 unset、`_OUT` 与 `_DROP`)。合并它们会把两种要采取不同行动的情况
  变成一种。
