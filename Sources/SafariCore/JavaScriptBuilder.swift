import Foundation

public enum JavaScriptBuilder {
    public static func eval(_ source: String, wrapAsJSON: Bool) -> String {
        guard wrapAsJSON else {
            return source
        }

        return """
        (() => {
          const source = \(literal(source));
          const value = (0, eval)(source);
          return JSON.stringify({ value: value === undefined ? null : value });
        })()
        """
    }

    public static func text(selector: String?) -> String {
        """
        (() => {
          const selector = \(optionalLiteral(selector));
          const element = selector ? document.querySelector(selector) : (document.body || document.documentElement);
          if (!element) return JSON.stringify({ ok: false, selector, error: "selector not found" });
          return JSON.stringify({ ok: true, selector, text: element.innerText ?? element.textContent ?? "" });
        })()
        """
    }

    public static func html(selector: String?) -> String {
        """
        (() => {
          const selector = \(optionalLiteral(selector));
          const element = selector ? document.querySelector(selector) : document.documentElement;
          if (!element) return JSON.stringify({ ok: false, selector, error: "selector not found" });
          return JSON.stringify({ ok: true, selector, html: selector ? element.outerHTML : document.documentElement.outerHTML });
        })()
        """
    }

    public static func click(selector: String) -> String {
        """
        (() => {
          const selector = \(literal(selector));
          const element = document.querySelector(selector);
          if (!element) return JSON.stringify({ ok: false, selector, error: "selector not found" });
          element.scrollIntoView({ block: "center", inline: "center" });
          if (typeof element.focus === "function") element.focus();
          element.click();
          return JSON.stringify({ ok: true, selector });
        })()
        """
    }

    public static func type(selector: String, text: String, clear: Bool, submit: Bool) -> String {
        """
        (() => {
          const selector = \(literal(selector));
          const text = \(literal(text));
          const shouldClear = \(clear ? "true" : "false");
          const shouldSubmit = \(submit ? "true" : "false");
          const element = document.querySelector(selector);
          if (!element) return JSON.stringify({ ok: false, selector, error: "selector not found" });

          element.scrollIntoView({ block: "center", inline: "center" });
          if (typeof element.focus === "function") element.focus();

          if ("value" in element) {
            const nextValue = shouldClear ? text : String(element.value ?? "") + text;
            const prototype = Object.getPrototypeOf(element);
            const descriptor = Object.getOwnPropertyDescriptor(prototype, "value");
            if (descriptor && descriptor.set) {
              descriptor.set.call(element, nextValue);
            } else {
              element.value = nextValue;
            }
          } else if (element.isContentEditable) {
            element.textContent = shouldClear ? text : String(element.textContent ?? "") + text;
          } else {
            return JSON.stringify({ ok: false, selector, error: "element is not editable" });
          }

          element.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: text }));
          element.dispatchEvent(new Event("change", { bubbles: true }));

          if (shouldSubmit) {
            const form = element.form || element.closest("form");
            if (form && typeof form.requestSubmit === "function") {
              form.requestSubmit();
            } else if (form) {
              form.submit();
            } else {
              element.dispatchEvent(new KeyboardEvent("keydown", { bubbles: true, key: "Enter" }));
              element.dispatchEvent(new KeyboardEvent("keyup", { bubbles: true, key: "Enter" }));
            }
          }

          return JSON.stringify({ ok: true, selector });
        })()
        """
    }

    public static func waitCheck(_ condition: WaitCondition) -> String {
        switch condition {
        case .selector(let selector):
            return """
            (() => JSON.stringify({ ok: document.querySelector(\(literal(selector))) !== null }))()
            """
        case .urlContains(let value):
            return """
            (() => JSON.stringify({ ok: window.location.href.includes(\(literal(value))) }))()
            """
        case .titleContains(let value):
            return """
            (() => JSON.stringify({ ok: document.title.includes(\(literal(value))) }))()
            """
        }
    }

    static func literal(_ value: String) -> String {
        let data = try! JSONEncoder().encode(value)
        return String(data: data, encoding: .utf8)!
    }

    private static func optionalLiteral(_ value: String?) -> String {
        value.map(literal) ?? "null"
    }
}
