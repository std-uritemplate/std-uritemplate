require 'stduritemplate'

RSpec.describe StdUriTemplate do
  it 'expands the RFC 6570 example' do
    expect(StdUriTemplate.expand('{?x,y}', { 'x' => '1024', 'y' => '768' })).to eq('?x=1024&y=768')
  end

  it 'rejects a nested list or map member with ArgumentError' do
    expect { StdUriTemplate.expand('{v}', { 'v' => [[1]] }) }.to raise_error(ArgumentError)
    expect { StdUriTemplate.expand('{v}', { 'v' => { 'a' => [1] } }) }.to raise_error(ArgumentError)
  end

  it 'rejects a DateTime member like a top-level DateTime' do
    require 'date'
    expect { StdUriTemplate.expand('{v}', { 'v' => [DateTime.new(2026, 12, 2)] }) }.to raise_error(ArgumentError)
  end
end
