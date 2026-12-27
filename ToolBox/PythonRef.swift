import Foundation

struct PyEntry: Identifiable, Hashable {
    let id: String
    let title: String
    let code: String
    var note: String = ""
}

struct PyGroup: Identifiable {
    let id: String
    let name: String
    let emoji: String
    let entries: [PyEntry]
}

enum PythonRef {
    static let groups: [PyGroup] = [
        PyGroup(id: "basic", name: "基础语法", emoji: "🔤", entries: [
            PyEntry(id: "var", title: "变量与类型", code: """
name = "小明"          # str
age = 18               # int
height = 1.75          # float
is_ok = True           # bool
nothing = None         # NoneType

print(type(age))       # <class 'int'>
print(f"{name} 今年 {age} 岁")   # f-string 最常用
""", note: "动态类型，变量不需要声明；f-string 里可直接写表达式。"),
            PyEntry(id: "fstring", title: "f-string 格式化", code: """
pi = 3.14159
print(f"{pi:.2f}")        # 3.14  保留两位
print(f"{1234567:,}")     # 1,234,567
print(f"{0.256:.1%}")     # 25.6%
print(f"{'hi':>10}")      # 右对齐宽度 10
print(f"{name=}")         # 调试用：name='小明'
"""),
            PyEntry(id: "if", title: "条件判断", code: """
score = 86
if score >= 90:
    level = "A"
elif score >= 80:
    level = "B"
else:
    level = "C"

# 三元表达式
level = "A" if score >= 90 else "B"

# 链式比较
if 0 <= score <= 100:
    print("合法")
"""),
            PyEntry(id: "loop", title: "循环", code: """
for i in range(3):          # 0 1 2
    print(i)

for idx, ch in enumerate("abc"):
    print(idx, ch)

while True:
    break

for i in range(10):
    if i % 2:
        continue

# 循环带 else：没被 break 才执行
for x in []:
    pass
else:
    print("空循环也会走到这里")
"""),
            PyEntry(id: "comp", title: "推导式", code: """
squares = [x * x for x in range(5)]           # [0,1,4,9,16]
evens = [x for x in range(10) if x % 2 == 0]
mapping = {k: v for k, v in zip("ab", [1, 2])}
unique = {x % 3 for x in range(10)}
gen = (x * 2 for x in range(3))               # 生成器，省内存
"""),
            PyEntry(id: "unpack", title: "解包与交换", code: """
a, b = 1, 2
a, b = b, a                  # 交换不用临时变量

first, *rest = [1, 2, 3, 4]  # first=1, rest=[2,3,4]
head, *mid, tail = range(5)

d = {"x": 1, "y": 2}
print({**d, "z": 3})         # 合并字典
""")
        ]),

        PyGroup(id: "str", name: "字符串", emoji: "🔡", entries: [
            PyEntry(id: "slice", title: "切片", code: """
s = "Hello, Python"
s[0]        # 'H'
s[-1]       # 'n'
s[7:]       # 'Python'
s[:5]       # 'Hello'
s[::2]      # 隔一个取一个
s[::-1]     # 反转
"""),
            PyEntry(id: "strmethod", title: "常用方法", code: """
s = "  Hello World  "
s.strip()                 # 'Hello World'
s.lower(), s.upper()
s.replace("World", "Py")
s.split()                 # ['Hello', 'World']
"-".join(["a", "b"])      # 'a-b'
s.startswith("  He")
s.find("World")           # 位置，找不到 -1
"abc123".isalnum()        # True
"42".zfill(5)             # '00042'
"""),
            PyEntry(id: "regex", title: "正则表达式", code: """
import re

m = re.search(r"(\\d{4})-(\\d{2})", "2026-12-27")
if m:
    print(m.group(1), m.group(2))    # 2026 12

nums = re.findall(r"\\d+", "a1b22c333")   # ['1','22','333']

text = re.sub(r"\\s+", " ", "a   b  c")   # 压缩空白
""", note: "原始字符串 r\"...\" 里反斜杠不用转义。"),
            PyEntry(id: "encode", title: "编码与格式化", code: """
"中文".encode("utf-8")        # bytes
b"\\xe4\\xb8\\xad".decode("utf-8")

"{}-{}".format(1, 2)
"%s=%d" % ("a", 1)            # 老式写法，读旧代码会见到
""")
        ]),

        PyGroup(id: "container", name: "容器", emoji: "📦", entries: [
            PyEntry(id: "list", title: "列表操作", code: """
nums = [3, 1, 2]
nums.append(4)          # 末尾追加
nums.insert(0, 0)       # 指定位置插入
nums.extend([5, 6])
nums.pop()              # 弹出末尾
nums.remove(1)          # 按值删，找不到报错
nums.sort(reverse=True) # 原地排序
nums[1:3] = []          # 切片删除
"""),
            PyEntry(id: "dict", title: "字典操作", code: """
d = {"a": 1}
d["b"] = 2
d.get("c")              # None，不报错
d.get("c", 0)           # 给默认值
d.setdefault("d", 3)    # 不存在才写入
d.pop("a", None)
for k, v in d.items():
    print(k, v)

d.update({"e": 5})
"""),
            PyEntry(id: "sort", title: "排序与比较", code: """
words = ["bb", "a", "ccc"]
sorted(words, key=len)                 # 按长度
sorted(words, key=lambda w: (-len(w), w))

people = [{"name": "a", "age": 30}, {"name": "b", "age": 20}]
people.sort(key=lambda p: p["age"])

max(people, key=lambda p: p["age"])
"""),
            PyEntry(id: "set", title: "集合", code: """
a = {1, 2, 3}
b = {3, 4}
a | b        # 并集
a & b        # 交集
a - b        # 差集
a ^ b        # 对称差
1 in a       # 成员判断，比 list 快
""")
        ]),

        PyGroup(id: "func", name: "函数与类", emoji: "🧩", entries: [
            PyEntry(id: "func", title: "函数定义", code: """
def greet(name, greeting="你好"):
    \"\"\"文档字符串\"\"\"
    return f"{greeting}，{name}"

greet("小明")
greet("小明", greeting="早上好")

def add_all(*args, **kwargs):
    return sum(args), kwargs

add_all(1, 2, 3, tag="x")
"""),
            PyEntry(id: "lambda", title: "lambda 与高阶函数", code: """
double = lambda x: x * 2

list(map(lambda x: x + 1, [1, 2]))
list(filter(lambda x: x > 0, [-1, 0, 1]))
from functools import reduce
reduce(lambda a, b: a + b, [1, 2, 3])   # 6
"""),
            PyEntry(id: "class", title: "类", code: """
class Device:
    count = 0                    # 类属性

    def __init__(self, name, rssi=-60):
        self.name = name         # 实例属性
        self.rssi = rssi
        Device.count += 1

    @property
    def strong(self):
        return self.rssi > -60

    def __repr__(self):
        return f"<Device {self.name} {self.rssi}>"

d = Device("AirPods")
print(d.strong, Device.count)
"""),
            PyEntry(id: "dataclass", title: "dataclass", code: """
from dataclasses import dataclass, field

@dataclass
class Profile:
    name: str
    tags: list[str] = field(default_factory=list)

    def label(self):
        return self.name or "未命名"

p = Profile("路由器")
print(p)     # Profile(name='路由器', tags=[])
""", note: "写数据类优先用 dataclass，自动生成 init/repr/eq。"),
            PyEntry(id: "inherit", title: "继承与多态", code: """
class Base:
    def run(self):
        raise NotImplementedError

class Child(Base):
    def run(self):
        return "child"
""")
        ]),

        PyGroup(id: "io", name: "文件与异常", emoji: "📁", entries: [
            PyEntry(id: "open", title: "读写文件", code: """
with open("a.txt", "w", encoding="utf-8") as f:
    f.write("hello\\n")

with open("a.txt", encoding="utf-8") as f:
    for line in f:
        print(line.rstrip())
""", note: "一定用 with，异常也能自动关文件。"),
            PyEntry(id: "json", title: "JSON", code: """
import json

data = {"name": "小明", "age": 18}
with open("a.json", "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)

with open("a.json", encoding="utf-8") as f:
    obj = json.load(f)

text = json.dumps(data, ensure_ascii=False)
"""),
            PyEntry(id: "try", title: "异常处理", code: """
try:
    value = int("abc")
except ValueError as e:
    print("解析失败", e)
except (KeyError, IndexError):
    pass
else:
    print("没出错才执行")
finally:
    print("总会执行")

# 主动抛出
raise ValueError("参数不对")
"""),
            PyEntry(id: "path", title: "pathlib 路径", code: """
from pathlib import Path

p = Path("data") / "a.txt"
p.exists()
p.suffix            # '.txt'
p.stem              # 'a'
p.parent

for f in Path(".").glob("*.py"):
    print(f.name)

p.write_text("hi", encoding="utf-8")
p.read_text(encoding="utf-8")
"""),
            PyEntry(id: "csv", title: "CSV", code: """
import csv

with open("a.csv", newline="", encoding="utf-8") as f:
    for row in csv.DictReader(f):
        print(row["name"])

with open("b.csv", "w", newline="", encoding="utf-8") as f:
    writer = csv.writer(f)
    writer.writerow(["name", "age"])
    writer.writerow(["小明", 18])
""", note: "open 必须带 newline=\"\"，否则 Windows 会多空行。")
        ]),

        PyGroup(id: "stdlib", name: "标准库", emoji: "🧰", entries: [
            PyEntry(id: "datetime", title: "日期时间", code: """
from datetime import datetime, date, timedelta

now = datetime.now()
now.strftime("%Y-%m-%d %H:%M")
datetime.strptime("2026-12-27", "%Y-%m-%d")
now + timedelta(days=7)
(now - timedelta(hours=3)).isoformat()
date.today().weekday()      # 0=周一
"""),
            PyEntry(id: "os", title: "系统与参数", code: """
import os, sys

os.path.exists("a.txt")
os.path.join("dir", "a.txt")
os.getenv("PATH")

sys.argv            # 命令行参数，argv[0] 是脚本名
sys.exit(1)
"""),
            PyEntry(id: "argparse", title: "命令行参数", code: """
import argparse

parser = argparse.ArgumentParser(description="示例")
parser.add_argument("path")
parser.add_argument("-n", "--num", type=int, default=10)
parser.add_argument("--verbose", action="store_true")
args = parser.parse_args()

print(args.path, args.num, args.verbose)
""", note: "需要更复杂 CLI 再用 click / typer。"),
            PyEntry(id: "subprocess", title: "调用外部命令", code: """
import subprocess

result = subprocess.run(["ls", "-l"], capture_output=True, text=True)
print(result.stdout, result.returncode)

subprocess.run("echo hi", shell=True, check=True)
""", note: "能不用 shell=True 就不用，参数列表更安全。"),
            PyEntry(id: "coll", title: "collections", code: """
from collections import Counter, defaultdict, deque

Counter("hello")                      # 计数
Counter([1, 1, 2]).most_common(1)     # [(1, 2)]

dd = defaultdict(list)
dd["a"].append(1)

q = deque([1, 2])
q.appendleft(0); q.pop()
"""),
            PyEntry(id: "iter", title: "itertools", code: """
import itertools as it

list(it.product("ab", [1, 2]))
list(it.combinations([1, 2, 3], 2))
list(it.permutations([1, 2], 2))
it.chain([1], [2, 3])
""")
        ]),

        PyGroup(id: "recipe", name: "常用片段", emoji: "🍳", entries: [
            PyEntry(id: "request", title: "请求接口", code: """
import json, urllib.request

req = urllib.request.Request("https://httpbin.org/get",
                             headers={"User-Agent": "demo"})
with urllib.request.urlopen(req, timeout=10) as resp:
    data = json.load(resp)

print(data["headers"])
""", note: "第三方项目通常用 requests：resp = requests.get(url, timeout=10)。"),
            PyEntry(id: "rename", title: "批量重命名", code: """
from pathlib import Path

for i, f in enumerate(sorted(Path("photos").glob("*.jpg")), start=1):
    f.rename(f.with_name(f"IMG_{i:03d}{f.suffix}"))
"""),
            PyEntry(id: "server", title: "临时 HTTP 服务", code: """
# 终端里直接跑，当前目录变成网站
python -m http.server 8000
"""),
            PyEntry(id: "venv", title: "虚拟环境", code: """
python -m venv .venv
# Windows
.venv\\Scripts\\activate
# macOS / Linux
source .venv/bin/activate

pip install requests
pip freeze > requirements.txt
"""),
            PyEntry(id: "timer", title: "计时与重试", code: """
import time

start = time.perf_counter()
# ... 做事
print(f"耗时 {time.perf_counter() - start:.3f}s")

def retry(fn, times=3, delay=0.5):
    for i in range(times):
        try:
            return fn()
        except Exception:
            if i == times - 1:
                raise
            time.sleep(delay)
""")
        ])
    ]
}

struct Snippet: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var code: String
    var updatedAt = Date()
}

final class SnippetStore: ObservableObject {
    @Published private(set) var items: [Snippet] = []
    private let key = "toolbox.snippets.v1"

    init() { load() }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([Snippet].self, from: data) else {
            items = []
            return
        }
        items = list.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func upsert(_ snippet: Snippet) {
        if let index = items.firstIndex(where: { $0.id == snippet.id }) {
            items[index] = snippet
        } else {
            items.append(snippet)
        }
        items.sort { $0.updatedAt > $1.updatedAt }
        persist()
    }

    func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        persist()
    }
}
