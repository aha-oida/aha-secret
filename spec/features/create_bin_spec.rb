feature 'Create Bin', type: :feature, js: true do
  def paste_into_field(field_id, text)
    page.execute_script(<<~JS, field_id, text)
      ((targetFieldId, pastedText) => {
        const field = document.getElementById(targetFieldId);
        const clipboardData = new DataTransfer();
        clipboardData.setData('text', pastedText);

        field.focus();

        const pasteEvent = new ClipboardEvent('paste', {
          bubbles: true,
          clipboardData
        });

        field.dispatchEvent(pasteEvent);

        field.value = pastedText;
        field.dispatchEvent(new Event('input', { bubbles: true }));
      })(...arguments);
    JS
  end

  scenario 'User creates a bin that is exact max size chars' do
    visit '/'
    fill_in 'bin[payload]', with: SecureRandom.alphanumeric(AppConfig.max_msg_length)
    click_button 'Create Secret'
    secret_url = find_by_id('secret-url', visible: true).value
    expect(secret_url).to include '/bins/'
  end

  scenario 'User creates a new bin' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    click_button 'Create Secret'
    secret_url = find('#secret-url', visible: true).value
    expect(secret_url).to include '/bins/'
  end

  scenario 'User creates a new bin and reveals with wrong link' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    click_button 'Create Secret'
    secret_url = find('#secret-url', visible: true).value
    visit secret_url + 'wrong'

    click_button 'Reveal'
    expect(page).to have_content 'This message was deleted from the server'
  end

  scenario 'User creates and reveals a bin' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    click_button 'Create Secret'
    secret_url = find('#secret-url').value
    visit secret_url
    page.execute_script(<<~JS)
      Object.defineProperty(navigator, 'clipboard', {
        configurable: true,
        value: {
          writeText: (text) => {
            window.copiedText = text;
            return Promise.resolve();
          }
        }
      });
    JS
    # Check that reveal button receives focus
    focused_element = page.evaluate_script('document.activeElement.id')
    expect(focused_element).to eq 'revealbutton'
    click_button 'Reveal'
    decrypted_secret = find('#dec-msg').value
    expect(decrypted_secret).to eq 'Hello, World!'
    expect(page.evaluate_script("document.querySelector('#copy-button-revealed img').naturalWidth")).to be > 0
    click_button 'copy-button-revealed'
    expect(page.evaluate_script('window.copiedText')).to eq decrypted_secret
  end

  scenario 'User creates a bin and reveals with wrong password' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    page.execute_script("document.getElementById('has_password').click()")
    # Wait for password field to appear and be visible
    expect(page).to have_field('add-password', visible: true)
    fill_in 'add-password', with: 'asdf'
    send_keys :tab
    click_button 'Create Secret'
    secret_url = find('#secret-url').value
    visit secret_url
    fill_in 'passwd', with: 'wrong'
    send_keys :tab
    click_button 'Unlock'
    expect(page).to have_content 'Decryption error'
  end

  scenario 'User creates and reveals a bin with password' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    page.execute_script("document.getElementById('has_password').click()")
    # Wait for password field to appear and be visible
    expect(page).to have_field('add-password', visible: true)
    fill_in 'add-password', with: 'asdf'
    send_keys :tab
    click_button 'Create Secret'
    secret_url = find('#secret-url').value
    visit secret_url
    # Check that password input receives focus
    focused_element = page.evaluate_script('document.activeElement.id')
    expect(focused_element).to eq 'passwd'
    fill_in 'passwd', with: 'asdf'
    send_keys :tab
    click_button 'Unlock'
    decrypted_secret = find('#dec-msg').value
    expect(decrypted_secret).to eq 'Hello, World!'
  end

  scenario 'User pastes password to reveal a protected bin' do
    visit '/'
    fill_in 'bin[payload]', with: 'Hello, World!'
    page.execute_script("document.getElementById('has_password').click()")
    expect(page).to have_field('add-password', visible: true)
    fill_in 'add-password', with: 'asdf'
    send_keys :tab
    click_button 'Create Secret'

    secret_url = find('#secret-url').value
    visit secret_url

    paste_into_field('passwd', 'asdf')

    password_field = find('#passwd')
    expect(password_field.value).to eq 'asdf'
    expect(page).to have_button('Unlock', disabled: false)
    click_button 'Unlock'

    decrypted_secret = find('#dec-msg').value
    expect(decrypted_secret).to eq 'Hello, World!'
  end

  scenario 'User pastes content exceeding max allowed characters' do
    visit '/'
    textarea = find('textarea[name="bin[payload]"]')

    # Simulate pasting content that exceeds the maxlength
    max_length = textarea[:maxlength].to_i
    oversized_content = 'a' * (max_length + 1)

    # Use JavaScript to simulate the paste event
    page.execute_script(<<~JS, oversized_content)
      const textarea = document.querySelector('textarea[name="bin[payload]"]');
      const event = new ClipboardEvent('paste', {
        clipboardData: new DataTransfer()
      });
      event.clipboardData.setData('text', arguments[0]);
      textarea.dispatchEvent(event);
    JS

    # Ensure the content was not pasted
    expect(textarea.value.length).to be <= max_length
    expect(textarea.value).to be_empty
    expect(page).to have_content 'Pasting this content exceeds the maximum allowed characters'
  end

  scenario 'Verify if a click on generate secret adds text to the textfield' do
    visit '/'
    find('#random-button').click
    textarea = find('#message')
    expect(textarea.value.length).to be == 17
  end

  scenario 'Generate secret honors disabled default character classes' do
    allow(AppConfig).to receive(:random_secret_symbols).and_return(false)
    allow(AppConfig).to receive(:random_secret_numbers).and_return(false)
    allow(AppConfig).to receive(:random_secret_capitals).and_return(false)
    allow(AppConfig).to receive(:random_secret_lowers).and_return(true)
    allow(AppConfig).to receive(:random_secret_default_length).and_return(16)

    visit '/'
    find('#random-button').click

    generated_secret = find('#message').value.chomp

    expect(generated_secret).to match(/\A[a-z]{16}\z/)
  end

  scenario 'Entropy display honors disabled default character classes' do
    allow(AppConfig).to receive(:random_secret_symbols).and_return(false)
    allow(AppConfig).to receive(:random_secret_numbers).and_return(false)
    allow(AppConfig).to receive(:random_secret_capitals).and_return(false)
    allow(AppConfig).to receive(:random_secret_lowers).and_return(true)
    allow(AppConfig).to receive(:random_secret_default_length).and_return(16)

    visit '/'

    entropy_text = find('#random_entropy').text
    entropy_value = entropy_text.delete_suffix('bit').to_f

    expect(entropy_value).to be > 75
  end

  scenario 'Verify if a click on customize shows the secret-settings' do
    visit '/'
    find(:xpath, "//label[input[@id='random_settings']]", visible: true).click
    expect(page).to have_selector('#randomSettings', visible: true)
  end

  scenario 'Regression: secret input should not reappear after navigating back' do
    visit '/'
    payload = "TOP-SECRET-#{SecureRandom.hex(4)}"
    fill_in 'bin[payload]', with: payload
    click_button 'Create Secret'

    secret_url = find('#secret-url', visible: true).value
    visit secret_url

    page.execute_script('history.back()')
    expect(page).to have_selector('#message', visible: :all)
    expect(page).to have_field('bin[payload]', with: '', visible: :all)
  end

  scenario 'User creates multiple links with independent encryption and tracks copy status' do
    visit '/'
    fill_in 'bin[payload]', with: 'Shared team secret'
    select '3', from: 'links-count'
    click_button 'Create Secret'

    expect(page).to have_selector('#multi-link-view', visible: true)
    expect(page).not_to have_selector('#single-link-view', visible: true)

    items = all('#secret-links-list .secret-link-item', count: 3)
    expect(items.map { |item| item.find('.secret-link-index').text }).to eq(['1.', '2.', '3.'])
    expect(items.map { |item| item.find('.secret-link-status').text }).to eq(%w[New New New])
    expect(items.map { |item| item['data-status'] }).to eq(%w[new new new])

    urls = items.map { |item| item.find('.secret-link-url').value }
    expect(urls.uniq.length).to eq(3)
    urls.each { |url| expect(url).to include('/bins/') }

    # Verify each link has a distinct bin ID, distinct key/IV fragment, and distinct DB ciphertext
    fragments = urls.map { |url| url.split('#', 2).last }
    expect(fragments.uniq.length).to eq(3)
    expect(Bin.count).to eq(3)
    expect(Bin.all.map(&:payload).uniq.length).to eq(3)

    page.execute_script(<<~JS)
      window.copiedTexts = [];
      Object.defineProperty(navigator, 'clipboard', {
        configurable: true,
        value: {
          writeText: (text) => {
            window.copiedTexts.push(text);
            return Promise.resolve();
          }
        }
      });
    JS

    # Copying link #2 marks only link #2 as Copied
    items[1].find('.secret-link-copy').click
    expect(items[1]).to have_css('.secret-link-status[data-status="copied"]', text: 'Copied')
    expect(items[1]['data-status']).to eq('copied')
    expect(items[0]).to have_css('.secret-link-status[data-status="new"]', text: 'New')
    expect(items[2]).to have_css('.secret-link-status[data-status="new"]', text: 'New')
    expect(page.evaluate_script('window.copiedTexts')).to eq([urls[1]])

    # Manual copy event on link #1 input also transitions link #1 to Copied
    page.execute_script("document.getElementById('secret-url-1').dispatchEvent(new Event('copy', { bubbles: true }))")
    expect(items[0]).to have_css('.secret-link-status[data-status="copied"]', text: 'Copied')
    expect(items[2]).to have_css('.secret-link-status[data-status="new"]', text: 'New')

    # Each link can be revealed independently once
    visit urls[0]
    click_button 'Reveal'
    expect(find('#dec-msg').value).to eq('Shared team secret')
    expect(Bin.count).to eq(2)

    # First link is now destroyed
    page.refresh
    expect(page).to have_content('This entry was not found')

    # Remaining links still decrypt the secret
    visit urls[1]
    click_button 'Reveal'
    expect(find('#dec-msg').value).to eq('Shared team secret')
    expect(Bin.count).to eq(1)

    visit urls[2]
    click_button 'Reveal'
    expect(find('#dec-msg').value).to eq('Shared team secret')
    expect(Bin.count).to eq(0)
  end

  scenario 'User creates multiple password-protected links and unlocks each independently' do
    visit '/'
    fill_in 'bin[payload]', with: 'Protected team secret'
    page.execute_script("document.getElementById('has_password').click()")
    expect(page).to have_field('add-password', visible: true)
    fill_in 'add-password', with: 'team-pass'
    select '2', from: 'links-count'
    click_button 'Create Secret'

    items = all('#secret-links-list .secret-link-item', count: 2)
    urls = items.map { |item| item.find('.secret-link-url').value }
    expect(urls.uniq.length).to eq(2)
    expect(Bin.count).to eq(2)
    expect(Bin.all.map(&:payload).uniq.length).to eq(2)
    expect(Bin.all.all?(&:has_password?)).to be true

    urls.each do |url|
      visit url
      fill_in 'passwd', with: 'team-pass'
      click_button 'Unlock'
      expect(find('#dec-msg').value).to eq('Protected team secret')
    end
    expect(Bin.count).to eq(0)
  end

  scenario 'Links count selector honors configured AppConfig.max_links' do
    allow(AppConfig).to receive(:max_links).and_return(4)
    visit '/'

    options = all('#links-count option').map(&:value)
    expect(options).to eq(%w[1 2 3 4])
  end

  scenario 'Single-link mode still works when AppConfig.max_links is 1' do
    allow(AppConfig).to receive(:max_links).and_return(1)
    visit '/'

    expect(page).not_to have_selector('#links-count')
    fill_in 'bin[payload]', with: 'Only one link allowed'
    click_button 'Create Secret'

    expect(page).to have_selector('#single-link-view', visible: true)
    expect(find('#secret-url', visible: true).value).to include('/bins/')
    expect(Bin.count).to eq(1)
  end

  scenario 'Multiple link statuses use German translations when locale is de' do
    allow(AppConfig).to receive(:app_locale).and_return('de')
    visit '/'

    fill_in 'bin[payload]', with: 'Geheimnis auf Deutsch'
    select '2', from: 'links-count'
    click_button 'Erstelle Nachricht'

    expect(page).to have_content('Teile die folgenden Links:')
    items = all('#secret-links-list .secret-link-item', count: 2)
    expect(items.map { |item| item.find('.secret-link-status').text }).to eq(%w[Neu Neu])

    page.execute_script(<<~JS)
      Object.defineProperty(navigator, 'clipboard', {
        configurable: true,
        value: {
          writeText: () => Promise.resolve()
        }
      });
    JS

    items[0].find('.secret-link-copy').click
    expect(items[0]).to have_css('.secret-link-status[data-status="copied"]', text: 'Kopiert')
    expect(items[1]).to have_css('.secret-link-status[data-status="new"]', text: 'Neu')
  end

  scenario 'Partial failure while creating multiple links preserves already created links and shows alert' do
    visit '/'
    page.execute_script(<<~JS)
      const originalFetch = window.fetch.bind(window);
      let postCalls = 0;
      window.fetch = (input, init) => {
        if (init && String(init.method).toLowerCase() === 'post') {
          postCalls += 1;
          if (postCalls === 3) {
            return Promise.resolve(new Response('Retry later', { status: 429 }));
          }
        }
        return originalFetch(input, init);
      };
    JS

    fill_in 'bin[payload]', with: 'Partial secret'
    select '3', from: 'links-count'
    click_button 'Create Secret'

    expect(page).to have_selector('#multi-link-view', visible: true)
    items = all('#secret-links-list .secret-link-item', count: 2)
    expect(items.length).to eq(2)
    expect(Bin.count).to eq(2)
    expect(page).to have_content('Only 2 of 3 links could be created.')
    expect(page).to have_content('Rate limit exceeded.')
  end
end
