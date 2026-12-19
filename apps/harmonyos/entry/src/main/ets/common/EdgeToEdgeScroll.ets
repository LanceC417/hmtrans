export interface ScrollInsets {
  top: number;
  bottom: number;
}

interface ViewportEdges {
  top: number;
  bottom: number;
}

/** 比较 ArkUI 同窗口坐标（vp），只将视口实际延伸的部分计入内容边距。 */
export class EdgeToEdgeScroll {
  private safe?: ViewportEdges;
  private scroll?: ViewportEdges;
  private insets: ScrollInsets = { top: 0, bottom: 0 };
  private onChange: (insets: ScrollInsets) => void;

  constructor(onChange: (insets: ScrollInsets) => void) {
    this.onChange = onChange;
  }

  measureSafe(area: Area): void {
    this.safe = this.edges(area);
    this.publish();
  }

  measureScroll(area: Area): void {
    this.scroll = this.edges(area);
    this.publish();
  }

  private edges(area: Area): ViewportEdges | undefined {
    const top = Number.parseFloat('' + area.globalPosition.y);
    const height = Number.parseFloat('' + area.height);
    if (!Number.isFinite(top) || !Number.isFinite(height) || height <= 0) {
      return undefined;
    }
    return { top, bottom: top + height };
  }

  private publish(): void {
    const safe = this.safe;
    const scroll = this.scroll;
    if (safe === undefined || scroll === undefined) {
      return;
    }
    const top = Math.max(0, Math.ceil(safe.top - scroll.top));
    const bottom = Math.max(0, Math.ceil(scroll.bottom - safe.bottom));
    // During viewport resizing the two Area notifications may observe different layout frames.
    if (top > 128 || bottom > 128 || (this.insets.top === top && this.insets.bottom === bottom)) {
      return;
    }
    this.insets = { top, bottom };
    this.onChange(this.insets);
  }
}

/** 滚动内容扩展与胶囊宿主扩展可能不同；只补仍侵入安全内容区的胶囊高度。 */
export function dockTailInset(scrollBottom: number, dockBottom: number, dockTop: number, gap: number): number {
  return scrollBottom + Math.max(0, dockTop + gap - dockBottom);
}
