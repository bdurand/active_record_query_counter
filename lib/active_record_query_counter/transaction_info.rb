# frozen_string_literal: true

module ActiveRecordQueryCounter
  # Data structure for storing the counts and timings of a transaction. Note that the start
  # and end times are monotonic time and not wall clock time.
  #
  # This structure deliberately does not hold the queries executed within the transaction so
  # that retaining it for the duration of a `count_queries` block stays cheap. The full query
  # details are only available transiently in the `transaction_time` notification payload
  # (see {ActiveRecordQueryCounter::TransactionDetails}).
  class TransactionInfo
    attr_reader :start_time, :end_time, :trace, :query_count, :gc_time, :cpu_time, :idle_time

    def initialize(start_time:, end_time:, trace:, query_count: 0, gc_time: 0.0, cpu_time: 0.0, idle_time: 0.0)
      @start_time = start_time
      @end_time = end_time
      @trace = trace
      @query_count = query_count
      @gc_time = gc_time
      @cpu_time = cpu_time
      @idle_time = idle_time
    end

    # Return the time spent in the transaction.
    #
    # @return [Float]
    def elapsed_time
      end_time - start_time
    end
  end
end
