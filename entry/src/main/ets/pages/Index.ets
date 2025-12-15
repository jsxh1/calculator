type Op = '+' | '-' | '*' | '/';

@Entry
@Component
struct Index {
  @State private display: string = '0';
  @State private expr: string = '';
  @State private hint: string = '';
  @State private justEvaluated: boolean = false;

  private readonly maxLen: number = 32;

  private isDigit(ch: string): boolean {
    return ch.length === 1 && ch >= '0' && ch <= '9';
  }

  private isOp(ch: string): boolean {
    return ch === '+' || ch === '-' || ch === '*' || ch === '/';
  }

  private normalizeOp(label: string): Op | null {
    if (label === '+') return '+';
    if (label === '-') return '-';
    if (label === '×') return '*';
    if (label === '÷') return '/';
    return null;
  }

  private safeSetDisplayFromExpr(): void {
    const shown = this.expr.replace(/\*/g, '×').replace(/\//g, '÷');
    this.display = shown.length > 0 ? shown : '0';
  }

  private clearAll(): void {
    this.expr = '';
    this.display = '0';
    this.hint = '';
    this.justEvaluated = false;
  }

  private backspace(): void {
    this.hint = '';
    if (this.expr.length === 0) {
      this.display = '0';
      return;
    }
    this.expr = this.expr.slice(0, -1);
    this.justEvaluated = false;
    this.safeSetDisplayFromExpr();
  }

  private appendDigit(d: string): void {
    this.hint = '';
    if (!this.isDigit(d)) return;

    if (this.justEvaluated) {
      this.expr = '';
      this.justEvaluated = false;
    }
    if (this.expr.length >= this.maxLen) return;

    const lastOpIdx = Math.max(
      this.expr.lastIndexOf('+'),
      this.expr.lastIndexOf('-'),
      this.expr.lastIndexOf('*'),
      this.expr.lastIndexOf('/')
    );
    const seg = this.expr.slice(lastOpIdx + 1);

    if (seg === '0') {
      this.expr = this.expr.slice(0, -1) + d;
    } else {
      this.expr += d;
    }
    this.safeSetDisplayFromExpr();
  }

  private appendDot(): void {
    this.hint = '';
    if (this.justEvaluated) {
      this.expr = '';
      this.justEvaluated = false;
    }
    if (this.expr.length >= this.maxLen) return;

    const lastOpIdx = Math.max(
      this.expr.lastIndexOf('+'),
      this.expr.lastIndexOf('-'),
      this.expr.lastIndexOf('*'),
      this.expr.lastIndexOf('/')
    );
    const seg = this.expr.slice(lastOpIdx + 1);

    if (seg.includes('.')) return;

    if (seg.length === 0) this.expr += '0.';
    else {
      const last = this.expr[this.expr.length - 1];
      if (this.isOp(last)) this.expr += '0.';
      else this.expr += '.';
    }
    this.safeSetDisplayFromExpr();
  }

  private appendOp(label: string): void {
    this.hint = '';
    const op = this.normalizeOp(label);
    if (!op) return;

    if (this.expr.length === 0) {
      if (op === '-') {
        this.expr = '-';
        this.safeSetDisplayFromExpr();
      }
      return;
    }

    this.justEvaluated = false;

    const last = this.expr[this.expr.length - 1];
    if (this.isOp(last)) {
      this.expr = this.expr.slice(0, -1) + op;
    } else if (last === '.') {
      this.expr = this.expr.slice(0, -1) + op;
    } else {
      this.expr += op;
    }
    this.safeSetDisplayFromExpr();
  }

  private evaluate(): void {
    this.hint = '';
    if (this.expr.length === 0) {
      this.display = '0';
      return;
    }

    let s = this.expr;
    while (s.length > 0) {
      const last = s[s.length - 1];
      if (this.isOp(last) || last === '.') s = s.slice(0, -1);
      else break;
    }
    if (s.length === 0 || s === '-') {
      this.expr = '';
      this.display = '0';
      return;
    }

    try {
      const tokens = this.tokenize(s);
      if (tokens.length === 0) {
        this.display = '0';
        this.expr = '';
        return;
      }

      const result = this.evalTokens(tokens);
      if (!Number.isFinite(result)) {
        this.hint = '结果无效';
        return;
      }

      const text = this.formatNumber(result);
      this.expr = text;
      this.display = text;
      this.justEvaluated = true;
    } catch (e) {
      if (this.hint.length === 0) this.hint = '表达式错误';
    }
  }

  private tokenize(input: string): Array<number | Op> {
    const out: Array<number | Op> = [];
    let i = 0;

    const pushNumber = (numStr: string) => {
      if (numStr === '' || numStr === '-' || numStr === '+') return;
      const n = Number(numStr);
      if (!Number.isFinite(n)) throw new Error('NaN');
      out.push(n);
    };

    while (i < input.length) {
      const ch = input[i];

      if (this.isOp(ch)) {
        if (ch === '-' && (out.length === 0 || typeof out[out.length - 1] === 'string')) {
          let j = i + 1;
          let num = '-';
          let dotCount = 0;
          while (j < input.length) {
            const c = input[j];
            if (this.isDigit(c)) {
              num += c;
              j++;
            } else if (c === '.') {
              dotCount++;
              if (dotCount > 1) break;
              num += c;
              j++;
            } else break;
          }
          if (num === '-') break;
          pushNumber(num);
          i = j;
          continue;
        }

        out.push(ch as Op);
        i++;
        continue;
      }

      if (this.isDigit(ch) || ch === '.') {
        let j = i;
        let num = '';
        let dotCount = 0;
        while (j < input.length) {
          const c = input[j];
          if (this.isDigit(c)) {
            num += c;
            j++;
          } else if (c === '.') {
            dotCount++;
            if (dotCount > 1) break;
            num += c;
            j++;
          } else break;
        }
        if (num === '.') num = '0.';
        pushNumber(num);
        i = j;
        continue;
      }

      i++;
    }

    while (out.length > 0 && typeof out[out.length - 1] === 'string') out.pop();
    while (out.length > 0 && typeof out[0] === 'string') out.shift();

    const cleaned: Array<number | Op> = [];
    for (let k = 0; k < out.length; k++) {
      const t = out[k];
      if (cleaned.length === 0) {
        if (typeof t === 'number') cleaned.push(t);
      } else {
        const prev = cleaned[cleaned.length - 1];
        if (typeof prev === 'number' && typeof t === 'string') cleaned.push(t);
        else if (typeof prev === 'string' && typeof t === 'number') cleaned.push(t);
      }
    }
    if (cleaned.length > 0 && typeof cleaned[cleaned.length - 1] === 'string') cleaned.pop();

    return cleaned;
  }

  private evalTokens(tokens: Array<number | Op>): number {
    if (tokens.length === 0 || typeof tokens[0] !== 'number') {
      throw new Error('empty');
    }

    const values: number[] = [];
    const ops: Op[] = [];

    values.push(tokens[0] as number);
    let i = 1;

    while (i < tokens.length - 1) {
      const op = tokens[i] as Op;
      const right = tokens[i + 1] as number;

      if (op === '*' || op === '/') {
        const left = values.pop();
        if (left === undefined) throw new Error('bad tokens');

        if (op === '*') {
          values.push(left * right);
        } else {
          if (right === 0) {
            this.hint = '不能除以 0';
            throw new Error('div0');
          }
          values.push(left / right);
        }
      } else {
        ops.push(op);
        values.push(right);
      }

      i += 2;
    }

    let result = values[0];
    for (let j = 0; j < ops.length; j++) {
      const op = ops[j];
      const val = values[j + 1];
      if (op === '+') result = result + val;
      else result = result - val;
    }
    return result;
  }

  private formatNumber(n: number): string {
    let s = n.toString();

    if (s.length > 16 && !s.includes('e') && s.includes('.')) {
      s = n.toFixed(10).replace(/\.?0+$/, '');
    }
    if (s.length > 16) {
      s = n.toPrecision(12).replace(/\.?0+e/, 'e').replace(/\.?0+$/, '');
    }
    if (s.length > this.maxLen) s = s.slice(0, this.maxLen);
    return s;
  }

  private onPress(label: string): void {
    if (label === 'C') return this.clearAll();
    if (label === '⌫') return this.backspace();
    if (label === '=') return this.evaluate();
    if (label === '.') return this.appendDot();

    const op = this.normalizeOp(label);
    if (op) return this.appendOp(label);

    if (this.isDigit(label)) return this.appendDigit(label);
  }

  // ---------- 颜色工具函数 ----------

  private keyBgColor(kind: 'num' | 'op' | 'func' | 'eq'): ResourceColor {
    if (kind === 'eq') {
      return 0xFF34C759; // 绿色
    }
    if (kind === 'op' || kind === 'func') {
      return 0xFF444444; // 运算符/功能键背景
    }
    return 0xFF333333;   // 数字键默认深灰
  }

  private keyTextColor(kind: 'num' | 'op' | 'func' | 'eq'): ResourceColor {
    if (kind === 'op') {
      return 0xFFFF9F0A; // 橙色
    }
    if (kind === 'func') {
      return 0xFFFF3B30; // 红色
    }
    return 0xFFFFFFFF;   // 其它白色
  }

  // ---------- UI ----------

  @Builder
  keyButton(label: string, kind: 'num' | 'op' | 'func' | 'eq' = 'num', grow: number = 1) {
    Button({ type: ButtonType.Normal }) {
      Text(label)
        .fontSize(24)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.keyTextColor(kind));
    }
    .layoutWeight(grow)
    .height(60)
    .backgroundColor(this.keyBgColor(kind))
    .borderRadius(24)
    .margin({ left: 6, right: 6, top: 6, bottom: 6 })
    .onClick(() => {
      if (label !== '') this.onPress(label);
    });
  }

  build() {
    Column() {
      // 显示区域
      Column() {
        Text(this.display)
          .fontSize(48)
          .fontWeight(FontWeight.Medium)
          .fontColor(0xFFFFFFFF)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.End);

        if (this.hint.length > 0) {
          Text(this.hint)
            .fontSize(14)
            .fontColor(0xFFFF9F0A)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.End)
            .margin({ top: 6 });
        }
      }
      .padding(20)
      .margin({ left: 12, right: 12, top: 24, bottom: 12 })
      .backgroundColor(0xFF222222)
      .borderRadius(16);

      // 按键区域
      Column() {
        Row() {
          this.keyButton('C', 'func');
          this.keyButton('⌫', 'func');
          this.keyButton('÷', 'op');
          this.keyButton('×', 'op');
        }
        Row() {
          this.keyButton('7', 'num');
          this.keyButton('8', 'num');
          this.keyButton('9', 'num');
          this.keyButton('-', 'op');
        }
        Row() {
          this.keyButton('4', 'num');
          this.keyButton('5', 'num');
          this.keyButton('6', 'num');
          this.keyButton('+', 'op');
        }
        Row() {
          this.keyButton('1', 'num');
          this.keyButton('2', 'num');
          this.keyButton('3', 'num');
          this.keyButton('=', 'eq');
        }
        Row() {
          this.keyButton('0', 'num', 2);
          this.keyButton('.', 'num');
          this.keyButton('', 'num'); // 占位，不触发点击
        }
      }
      .padding(10)
      .margin({ left: 6, right: 6, bottom: 20 });
    }
    .width('100%')
    .height('100%')
    .backgroundColor(0xFF111111);
  }
}
