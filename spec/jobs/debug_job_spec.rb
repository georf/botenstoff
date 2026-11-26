# frozen_string_literal: true

RSpec.describe DebugJob do
  it 'knows the log file' do
    expect(RailsLogParser::Parser.log_path).to eq(Rails.root.join('log/test.log').to_s)
  end

  it 'runs without a mail when nothing happened' do
    job = described_class.new
    allow(job).to receive(:send_message)
    empty_log = Rails.root.join('spec/fixtures/files/empty.log').to_s
    allow(RailsLogParser::Parser).to receive(:log_path).and_return(empty_log)
    expect { job.perform_now }.not_to raise_error
    expect(job).not_to have_received(:send_message)
  end
end
