require 'stduritemplate'

RSpec.describe StdUriTemplate do
  it 'expands the RFC 6570 example' do
    expect(StdUriTemplate.expand('{?x,y}', { 'x' => '1024', 'y' => '768' })).to eq('?x=1024&y=768')
  end
end
