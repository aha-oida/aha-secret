function stringToBytes(str) {
  return new TextEncoder().encode(str);
}

function bytesToBase64(arr) {
  return window.btoa(Array.from(arr, (b) => String.fromCharCode(b)).join(""));
}

async function getKey(password, salt) {
  const passwordBytes = stringToBytes(password);

  const initialKey = await window.crypto.subtle.importKey(
    "raw",
    passwordBytes,
    { name: "PBKDF2" },
    false,
    ["deriveKey"]
  );

  return window.crypto.subtle.deriveKey(
    { name: "PBKDF2", salt, iterations: 100000, hash: "SHA-256" },
    initialKey,
    { name: "AES-GCM", length: 256 },
    false,
    ["encrypt", "decrypt"]
  );
}

async function encryptWithPassword(plaintext, password) {
  const salt = window.crypto.getRandomValues(new Uint8Array(16));
  const key = await getKey(password, salt);
  const iv = window.crypto.getRandomValues(new Uint8Array(12));
  const contentBytes = stringToBytes(plaintext);
  const cipher = new Uint8Array(
    await window.crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, contentBytes)
  );
  return JSON.stringify({
    salt: bytesToBase64(salt),
    iv: bytesToBase64(iv),
    cipher: bytesToBase64(cipher),
  });
}

async function generateEncryptionKey() {
  const key = await window.crypto.subtle.generateKey(
    {
      name: "AES-GCM",
      length: 256,
    },
    true,
    ["encrypt", "decrypt"]
  );

  const rawKey = new Uint8Array(await window.crypto.subtle.exportKey("raw", key));
  return { key, base64Key: bytesToBase64(rawKey) };
}

async function encryptPayload(plaintext, hasPassword, password) {
  const innerPlaintext = hasPassword
    ? await encryptWithPassword(plaintext, password)
    : plaintext;

  const { key, base64Key } = await generateEncryptionKey();
  // The iv must never be reused with a given key.
  const iv = window.crypto.getRandomValues(new Uint8Array(12));
  const encoded = stringToBytes(innerPlaintext);
  const ciphertext = new Uint8Array(
    await window.crypto.subtle.encrypt(
      {
        name: "AES-GCM",
        iv,
      },
      key,
      encoded
    )
  );

  return {
    cipher: bytesToBase64(ciphertext),
    base64Key,
    base64Iv: bytesToBase64(iv),
  };
}

function buildSecretUrl(id, base64Key, base64Iv) {
  /* replace normal b64, with urlsafe b64. we keep the '=' */
  const urlSafeKey = base64Key.replace(/\+/g, "-").replace(/\//g, "_");
  const urlSafeIv = base64Iv.replace(/\+/g, "-").replace(/\//g, "_");
  const basePath = window.location.origin + window.location.pathname.replace(/\/?$/, "/");
  return `${basePath}bins/${id}#${urlSafeKey}&${urlSafeIv}`;
}

function getSelectedLinksCount() {
  const select = document.getElementById("links-count");
  if (!select) {
    return 1;
  }
  const parsed = parseInt(select.value, 10);
  if (!Number.isInteger(parsed) || parsed < 1) {
    return 1;
  }
  return parsed;
}

async function submitEncryptedBin(cipher, retention, hasPassword, authenticityToken) {
  const response = await fetch("/", {
    method: "post",
    body: `bin[payload]=${encodeURIComponent(cipher)}&retention=${encodeURIComponent(retention)}&authenticity_token=${encodeURIComponent(authenticityToken)}&bin[has_password]=${hasPassword}`,
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
    },
  });

  if (response.ok) {
    return response.json();
  }

  if (response.status === 429) {
    throw { type: "rateLimit" };
  }

  let serverMessage = null;
  try {
    const err = await response.json();
    if (err && err.msg) {
      serverMessage = Array.isArray(err.msg) ? err.msg.join(", ") : String(err.msg);
    }
  } catch {
    // Non-JSON error response; fall through to generic message
  }

  if (serverMessage) {
    throw { type: "server", message: serverMessage };
  }
  throw { type: "generic" };
}

function resolveErrorMessage(error) {
  const messages = document.getElementById("error-messages");
  if (error && error.type === "rateLimit") {
    return messages?.dataset.rateLimitExceeded || "Rate limit exceeded.";
  }
  if (error && error.type === "server" && error.message) {
    return error.message;
  }
  return messages?.dataset.createSecretError || "Unknown error";
}

function showSingleLink(linkData) {
  const encKey = document.getElementById("enc-key");
  const encIv = document.getElementById("enc-iv");
  if (encKey) {
    encKey.textContent = linkData.base64Key;
  }
  if (encIv) {
    encIv.textContent = linkData.base64Iv;
  }

  const singleView = document.getElementById("single-link-view");
  const multiView = document.getElementById("multi-link-view");
  const linksList = document.getElementById("secret-links-list");

  if (linksList) {
    linksList.replaceChildren();
  }
  multiView?.classList.add("hidden");
  singleView?.classList.remove("hidden");

  const secretElement = document.getElementById("secret-url");
  secretElement.value = linkData.url;
  secretElement.style.display = "block";

  document.getElementById("enc-pane").style.display = "block";
  document.getElementById("enc-form").style.display = "none";
}

function markLinkItemCopied(item) {
  const multiView = document.getElementById("multi-link-view");
  const copiedLabel = multiView?.dataset.statusCopied || "Copied";

  item.dataset.status = "copied";
  item.classList.add("secret-link-item--copied");

  const statusBadge = item.querySelector(".secret-link-status");
  if (statusBadge) {
    statusBadge.textContent = copiedLabel;
    statusBadge.dataset.status = "copied";
    statusBadge.classList.remove("secret-link-status--new");
    statusBadge.classList.add("secret-link-status--copied");
  }
}

function copyLinkItem(item, input, tooltip) {
  input.select();
  input.setSelectionRange(0, input.value.length);

  const onCopied = () => {
    markLinkItemCopied(item);
    if (tooltip) {
      tooltip.textContent = tooltip.dataset.copied;
    }
  };

  if (navigator.clipboard && typeof navigator.clipboard.writeText === "function") {
    navigator.clipboard
      .writeText(input.value)
      .then(onCopied)
      .catch(() => {
        if (document.execCommand && document.execCommand("copy")) {
          onCopied();
        }
      });
  } else if (document.execCommand && document.execCommand("copy")) {
    onCopied();
  }
}

function buildLinkListItem(url, index, labels) {
  const item = document.createElement("li");
  item.className = "secret-link-item";
  item.dataset.status = "new";
  item.dataset.linkIndex = String(index);

  const indexSpan = document.createElement("span");
  indexSpan.className = "secret-link-index";
  indexSpan.textContent = `${index}.`;

  const input = document.createElement("input");
  input.type = "text";
  input.className = "textinput secret-link-url";
  input.readOnly = true;
  input.id = `secret-url-${index}`;
  input.value = url;
  input.setAttribute("aria-label", `Link ${index}`);
  input.addEventListener("copy", () => markLinkItemCopied(item));

  const tooltipWrapper = document.createElement("div");
  tooltipWrapper.className = "tooltip";

  const copyButton = document.createElement("button");
  copyButton.type = "button";
  copyButton.className = "icon secret-link-copy";
  copyButton.setAttribute("aria-label", `${labels.copyText} #${index}`);

  const tooltipSpan = document.createElement("span");
  tooltipSpan.className = "tooltiptext";
  tooltipSpan.dataset.text = labels.copyText;
  tooltipSpan.dataset.copied = labels.copiedText;
  tooltipSpan.textContent = labels.copyText;

  const copyIcon = document.createElement("img");
  copyIcon.src = "/images/copy.svg";
  copyIcon.width = 24;
  copyIcon.height = 24;
  copyIcon.alt = "";
  copyIcon.setAttribute("aria-hidden", "true");

  copyButton.appendChild(tooltipSpan);
  copyButton.appendChild(copyIcon);
  copyButton.addEventListener("click", () => copyLinkItem(item, input, tooltipSpan));
  copyButton.addEventListener("mouseout", () => {
    tooltipSpan.textContent = tooltipSpan.dataset.text;
  });
  tooltipWrapper.appendChild(copyButton);

  const statusSpan = document.createElement("span");
  statusSpan.className = "secret-link-status secret-link-status--new";
  statusSpan.dataset.status = "new";
  statusSpan.textContent = labels.statusNew;

  item.appendChild(indexSpan);
  item.appendChild(input);
  item.appendChild(tooltipWrapper);
  item.appendChild(statusSpan);

  return item;
}

function showMultipleLinks(links) {
  const singleView = document.getElementById("single-link-view");
  const multiView = document.getElementById("multi-link-view");
  const linksList = document.getElementById("secret-links-list");

  singleView?.classList.add("hidden");
  multiView?.classList.remove("hidden");

  const labels = {
    statusNew: multiView?.dataset.statusNew || "New",
    statusCopied: multiView?.dataset.statusCopied || "Copied",
    copyText: multiView?.dataset.copyText || "Copy to clipboard",
    copiedText: multiView?.dataset.copiedText || "Copied",
  };

  linksList.replaceChildren();
  links.forEach((linkData, idx) => {
    linksList.appendChild(buildLinkListItem(linkData.url, idx + 1, labels));
  });

  document.getElementById("enc-pane").style.display = "block";
  document.getElementById("enc-form").style.display = "none";
}

async function encryptEvent() {
  const submitButton = document.getElementById("create-secret");
  if (submitButton?.disabled) {
    return;
  }

  resetAlert();
  if (submitButton) {
    submitButton.setAttribute("disabled", "disabled");
  }

  const plaintext = document.getElementById("message").value;
  const hasPassword = document.getElementById("has_password").checked;
  const password = document.getElementById("add-password").value;
  const retention = document.getElementById("retention").value;
  const authenticityToken = getAuthenticityToken();
  const linkCount = getSelectedLinksCount();

  const createdLinks = [];

  try {
    for (let i = 0; i < linkCount; i += 1) {
      const { cipher, base64Key, base64Iv } = await encryptPayload(
        plaintext,
        hasPassword,
        password
      );
      const res = await submitEncryptedBin(
        cipher,
        retention,
        hasPassword,
        authenticityToken
      );
      createdLinks.push({
        id: res.id,
        url: buildSecretUrl(res.id, base64Key, base64Iv),
        base64Key,
        base64Iv,
      });
    }

    if (linkCount === 1) {
      showSingleLink(createdLinks[0]);
    } else {
      showMultipleLinks(createdLinks);
    }
    clearSensitiveFields();
  } catch (error) {
    const reason = resolveErrorMessage(error);
    if (createdLinks.length > 0) {
      showMultipleLinks(createdLinks);
      clearSensitiveFields();
      const messages = document.getElementById("error-messages");
      const partialTemplate = messages?.dataset.createLinksPartialError;
      const partialText = partialTemplate
        ? partialTemplate
            .replace("__CREATED__", String(createdLinks.length))
            .replace("__TOTAL__", String(linkCount))
        : `${createdLinks.length}/${linkCount}`;
      setAlert(`${partialText} ${reason}`, false);
    } else {
      setAlert(reason, false);
      document.getElementById("enc-pane").style.display = "none";
      document.getElementById("enc-form").style.display = "block";
    }
  } finally {
    if (submitButton) {
      const stillNeedsPassword =
        document.getElementById("has_password")?.checked &&
        (document.getElementById("add-password")?.value.length || 0) === 0;
      if (!stillNeedsPassword) {
        submitButton.removeAttribute("disabled");
      }
    }
  }
}

const messageEle = document.getElementById("message");
const counterEle = document.getElementById("msg-counter");

function updateLenghtdisplay() {
  if (!messageEle || !counterEle) {
    return;
  }
  // Get the `maxlength` attribute
  const maxLength = messageEle.getAttribute("maxlength");
  // Count the current number of characters
  const currentLength = messageEle.value.length;
  counterEle.textContent = `${currentLength}/${maxLength}`;
}

messageEle?.addEventListener("keyup", updateLenghtdisplay);
messageEle?.addEventListener("input", updateLenghtdisplay);

const encryptionForm = document.querySelector("#enc-form form");

encryptionForm?.addEventListener("submit", async function (e) {
  e.preventDefault();
  await encryptEvent();
});

// Clear form fields whenever the page is shown (covers BFCache restores and regular navigation)
function clearSensitiveFields() {
  const messageField = document.getElementById("message");
  const passwordField = document.getElementById("add-password");

  if (messageField) {
    messageField.value = "";
  }
  if (passwordField) {
    passwordField.value = "";
  }
  updateLenghtdisplay();
}

// Clear sensitive fields whenever the page is shown, including BFCache restores
window.addEventListener("pageshow", function () {
  clearSensitiveFields();
});
