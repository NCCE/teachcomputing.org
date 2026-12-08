module Certificates
  module CSAccelerator
    class AutoEnrolmentsController < ApplicationController
      include ConfirmsUnenrolment

      private

      def unenrol_programme
        Programme.cs_accelerator
      end
    end
  end
end
